import SwiftUI
import UniformTypeIdentifiers
import Shared

/// Sauvegarde : export et import de toutes les données dans un fichier JSON.
struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var exporting = false
    @State private var importing = false
    @State private var confirmImport: URL?
    @State private var document = BackupDocument(text: "")
    @State private var message: String?
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Button {
                        document = BackupDocument(text: model.read { $0.exportJson() })
                        exporting = true
                    } label: {
                        Label("Exporter les données", systemImage: "square.and.arrow.up")
                    }
                    Button {
                        importing = true
                    } label: {
                        Label("Importer une sauvegarde", systemImage: "square.and.arrow.down")
                    }
                } header: {
                    Text("Sauvegarde")
                } footer: {
                    Text("L'export enregistre joueurs, parcours et parties dans un fichier (Fichiers, iCloud Drive…). L'import remplace toutes les données actuelles.")
                }
                Section("À propos") {
                    LabeledContent("Version", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")
                    Link("Code source sur GitHub", destination: URL(string: "https://github.com/ccuq/chcu-score")!)
                    LabeledContent("Licence", value: "PolyForm Noncommercial 1.0.0")
                }
            }
            .navigationTitle("Réglages")
            .fileExporter(isPresented: $exporting, document: document, contentType: .json,
                          defaultFilename: "chcu-score-\(Date().formatted(.iso8601.year().month().day()))") { result in
                if case .success = result { message = "Sauvegarde enregistrée." }
                if case .failure(let e) = result { error = e.localizedDescription }
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
                switch result {
                case .success(let url): confirmImport = url
                case .failure(let e): error = e.localizedDescription
                }
            }
            .confirmationDialog("Remplacer toutes les données par cette sauvegarde ?",
                                isPresented: Binding(get: { confirmImport != nil }, set: { if !$0 { confirmImport = nil } }),
                                titleVisibility: .visible) {
                Button("Importer", role: .destructive) {
                    if let url = confirmImport { importFile(url) }
                }
            }
            .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("OK", role: .cancel) {}
            }
            .errorAlert($error)
        }
    }

    private func importFile(_ url: URL) {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        do {
            let text = try String(contentsOf: url, encoding: .utf8)
            error = model.write { try $0.importJson(text: text) }
            if error == nil { message = "Sauvegarde importée." }
        } catch {
            self.error = error.localizedDescription
        }
    }
}

struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var text: String

    init(text: String) { self.text = text }

    init(configuration: ReadConfiguration) throws {
        text = configuration.file.regularFileContents.flatMap { String(data: $0, encoding: .utf8) } ?? ""
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}
