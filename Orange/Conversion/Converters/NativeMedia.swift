import AVFoundation

/// Conversões de vídeo e áudio só com o macOS, sem ffmpeg.
enum NativeMedia {
    /// Troca só a embalagem (MOV ↔ MP4), sem recomprimir. Devolve false quando
    /// os codecs não cabem com segurança no formato de saída.
    static func canRewrap(_ source: URL, to ext: String) async -> Bool {
        guard fileType(ext) != nil else { return false }
        let asset = AVURLAsset(url: source)
        guard let video = try? await asset.loadTracks(withMediaType: .video), !video.isEmpty,
              let audio = try? await asset.loadTracks(withMediaType: .audio) else { return false }
        let videoCodecs: Set<FourCharCode> = [kCMVideoCodecType_H264, kCMVideoCodecType_HEVC]
        let audioCodecs: Set<FourCharCode> = [kAudioFormatMPEG4AAC, kAudioFormatMPEG4AAC_HE, kAudioFormatMPEG4AAC_LD]
        guard await uses(video, only: videoCodecs) else { return false }
        return await uses(audio, only: audioCodecs)
    }

    private static func uses(_ tracks: [AVAssetTrack], only allowed: Set<FourCharCode>) async -> Bool {
        for track in tracks {
            guard let formats = try? await track.load(.formatDescriptions),
                  formats.allSatisfy({ allowed.contains(CMFormatDescriptionGetMediaSubType($0)) }) else { return false }
        }
        return true
    }

    private static func fileType(_ ext: String) -> AVFileType? {
        switch ext {
        case "mp4": return .mp4
        case "mov": return .mov
        default: return nil
        }
    }

    static func exportVideo(_ source: URL, to destination: URL, rewrap: Bool, progress: @escaping (Double) -> Void) async throws {
        let preset = rewrap ? AVAssetExportPresetPassthrough : AVAssetExportPresetHighestQuality
        guard let type = fileType(destination.pathExtension.lowercased()),
              let session = AVAssetExportSession(asset: AVURLAsset(url: source), presetName: preset),
              session.supportedFileTypes.contains(type) else {
            throw ConversionError.toolMissing("ffmpeg")
        }
        session.outputURL = destination
        session.outputFileType = type
        session.shouldOptimizeForNetworkUse = true
        let ticker = Task {
            while !Task.isCancelled {
                progress(min(0.99, Double(session.progress)))
                try? await Task.sleep(nanoseconds: 200_000_000)
            }
        }
        await withTaskCancellationHandler { await session.export() } onCancel: { session.cancelExport() }
        ticker.cancel()
        guard session.status == .completed else {
            try? FileManager.default.removeItem(at: destination)
            if session.status == .cancelled { throw ConversionError.cancelled }
            throw session.error ?? ConversionError.writeFailed(destination.lastPathComponent)
        }
        progress(1)
    }

    static let audioOutputs: Set<String> = ["m4a", "wav", "aiff", "flac"]

    /// `afconvert` vem com o macOS.
    static func convertAudio(_ source: URL, to destination: URL) async throws {
        let recipes: [[String]]
        switch destination.pathExtension.lowercased() {
        // 192 kbps não existe para todo áudio (mono, 22 kHz); nesse caso o macOS escolhe.
        case "m4a": recipes = [["-f", "m4af", "-d", "aac", "-b", "192000"], ["-f", "m4af", "-d", "aac"]]
        case "wav": recipes = [["-f", "WAVE", "-d", "LEI16"]]
        case "aiff": recipes = [["-f", "AIFF", "-d", "BEI16"]]
        case "flac": recipes = [["-f", "flac", "-d", "flac"]]
        default: throw ConversionError.toolMissing("ffmpeg")
        }
        var lastError: Error = ConversionError.toolMissing("ffmpeg")
        for recipe in recipes {
            do {
                try await ProcessRunner.check(URL(fileURLWithPath: "/usr/bin/afconvert"), recipe + [source.path, destination.path])
                return
            } catch {
                try? FileManager.default.removeItem(at: destination)
                lastError = error
            }
        }
        throw lastError
    }
}
