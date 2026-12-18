import AppKit

/// Pergunta ao GitHub, uma vez por dia, se saiu versão nova. Só avisa: quem baixa e instala é a pessoa.
@MainActor
final class UpdateChecker {
    static let shared = UpdateChecker()
    struct Release: Codable { let tag_name: String; let html_url: String
        var version: String { tag_name.trimmingCharacters(in: CharacterSet(charactersIn: "vV")) } }

    private(set) var available: Release?
    private var timer: Timer?

    func start() {
        // A consulta é diária; o aviso precisa continuar no menu quando o app reabre.
        if let data = UserDefaults.standard.data(forKey: "availableUpdate"), let saved = try? JSONDecoder().decode(Release.self, from: data), Self.isNewer(saved.version, than: Brand.version) { available = saved }
        checkIfDue()
        timer = Timer.scheduledTimer(withTimeInterval: 3600, repeats: true) { _ in Task { @MainActor in UpdateChecker.shared.checkIfDue() } }
    }

    private func checkIfDue() {
        let last = UserDefaults.standard.object(forKey: "lastUpdateCheck") as? Date ?? .distantPast
        guard AppSettings.shared.checkUpdates, Date().timeIntervalSince(last) > 86_400 else { return }
        Task { try? await refresh() }
    }

    private func refresh() async throws {
        let release = try await Self.latest()
        UserDefaults.standard.set(Date(), forKey: "lastUpdateCheck")
        available = Self.isNewer(release.version, than: Brand.version) ? release : nil
        UserDefaults.standard.set(available.flatMap { try? JSONEncoder().encode($0) }, forKey: "availableUpdate")
    }

    func checkNow() {
        Task {
            let alert = NSAlert()
            do {
                try await refresh()
                if let available {
                    alert.messageText = "Saiu a versão \(available.version)"
                    alert.informativeText = "Você usa a \(Brand.version). Baixe o instalador e arraste para Aplicativos."
                    alert.addButton(withTitle: "Ver no GitHub"); alert.addButton(withTitle: "Depois")
                } else {
                    alert.messageText = "Nenhuma versão nova"
                    alert.informativeText = "Você usa a \(Brand.version)."
                }
            } catch {
                alert.messageText = "Não consegui verificar"
                alert.informativeText = "Confira a internet e tente de novo."
            }
            NSApp.activate(ignoringOtherApps: true)
            if alert.runModal() == .alertFirstButtonReturn, available != nil { openPage() }
        }
    }

    func openPage() {
        guard let url = available.flatMap({ URL(string: $0.html_url) }), url.scheme == "https", url.host == "github.com" else { return }
        NSWorkspace.shared.open(url)
    }

    nonisolated static func latest() async throws -> Release {
        var request = URLRequest(url: URL(string: "https://api.github.com/repos/JhonyWill1108/orange-circle/releases/latest")!, timeoutInterval: 15)
        request.setValue("OrangeCircle", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode(Release.self, from: data)
    }

    /// Compara número por número: 1.10.0 é mais nova que 1.9.0.
    nonisolated static func isNewer(_ a: String, than b: String) -> Bool {
        let x = a.split(separator: ".").map { Int($0) ?? 0 }, y = b.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(x.count, y.count) {
            let p = i < x.count ? x[i] : 0, q = i < y.count ? y[i] : 0
            if p != q { return p > q }
        }
        return false
    }
}
