import AppKit

/// Lê os arquivos selecionados no Finder. O macOS pede permissão na primeira vez.
@MainActor
enum FinderSelection {
    enum Failure: Error { case permissionDenied, other(String) }

    private static let source = """
    tell application "Finder" to set chosen to selection as alias list
    set paths to {}
    repeat with anItem in chosen
        set end of paths to POSIX path of anItem
    end repeat
    return paths
    """

    static func read() -> Result<[URL], Failure> {
        var error: NSDictionary?
        guard let result = NSAppleScript(source: source)?.executeAndReturnError(&error), error == nil else {
            let code = error?[NSAppleScript.errorNumber] as? Int
            if code == -1743 { return .failure(.permissionDenied) }
            return .failure(.other(error?[NSAppleScript.errorMessage] as? String ?? "erro desconhecido"))
        }
        guard result.numberOfItems > 0 else { return .success([]) }
        let urls = (1...result.numberOfItems).compactMap { result.atIndex($0)?.stringValue }.map { URL(fileURLWithPath: $0) }
        return .success(urls)
    }

    static func explain(_ failure: Failure) {
        let alert = NSAlert()
        switch failure {
        case .permissionDenied:
            alert.messageText = "O \(Brand.name) precisa de acesso ao Finder"
            alert.informativeText = "Em Ajustes do Sistema → Privacidade e Segurança → Automação, ative o Finder para o \(Brand.name). Arrastar arquivos funciona sem essa permissão."
            alert.addButton(withTitle: "Abrir Ajustes")
            alert.addButton(withTitle: "Agora não")
        case .other(let message):
            alert.messageText = "Não consegui ler a seleção do Finder"
            alert.informativeText = message
        }
        NSApp.activate(ignoringOtherApps: true)
        let response = alert.runModal()
        if case .permissionDenied = failure, response == .alertFirstButtonReturn,
           let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation") {
            NSWorkspace.shared.open(url)
        }
    }

    static func explainEmpty() {
        let alert = NSAlert()
        alert.messageText = "Nenhum arquivo selecionado"
        alert.informativeText = "Selecione um ou mais arquivos no Finder e tente de novo."
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }
}
