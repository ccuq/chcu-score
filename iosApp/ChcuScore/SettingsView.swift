import SwiftUI
import UniformTypeIdentifiers
import Shared

/// Réglages : sauvegarde automatique sur iCloud, restauration, envoi de la sauvegarde, parties supprimées.
struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var searching = false
    @State private var iCloudBackup: BackupStore.Found?
    @State private var choosingRestore = false
    @State private var importing = false
    @State private var working = false
    @State private var sharedFile: SharedFile?
    @State private var message: String?
    @State private var error: String?
    @AppStorage("appearance") private var appearance = 0

    var body: some View {
        NavigationStack {
            Form {
                Section("Affichage") {
                    Picker("Apparence", selection: $appearance) {
                        Text("Automatique").tag(0)
                        Text("Clair").tag(1)
                        Text("Sombre").tag(2)
                    }
                }

                Section {
                    LabeledContent("Dernière sauvegarde", value: lastBackupText)
                    if !BackupStore.shared.iCloudAvailable {
                        Text("iCloud n'est pas disponible sur cet iPhone : la sauvegarde reste dans l'appli et serait perdue avec elle. Connectez-vous à iCloud et activez iCloud Drive.")
                            .font(.footnote)
                            .foregroundStyle(.orange)
                    }
                    Button {
                        working = true
                        model.backup { e in
                            working = false
                            if let e { error = e } else { message = "Sauvegarde effectuée." }
                        }
                    } label: {
                        Label("Sauvegarder maintenant", systemImage: "icloud.and.arrow.up")
                    }
                } header: {
                    Text("Sauvegarde automatique")
                } footer: {
                    Text("Faite en quittant l'appli et à la fin de chaque partie, dans le dossier « CHCU Score » d'iCloud Drive. Ce fichier unique contient toutes les données et reste disponible même si l'appli est supprimée.")
                }

                Section {
                    Button {
                        searching = true
                        BackupStore.shared.findICloudBackup { result in
                            iCloudBackup = result
                            searching = false
                            choosingRestore = true
                        }
                    } label: {
                        Label("Restaurer une sauvegarde…", systemImage: "arrow.counterclockwise")
                    }
                    Button {
                        do {
                            sharedFile = SharedFile(url: try BackupStore.shared.shareableFile(model.read { $0.exportJson() }))
                        } catch {
                            self.error = error.localizedDescription
                        }
                    } label: {
                        Label("Envoyer la sauvegarde", systemImage: "square.and.arrow.up")
                    }
                } header: {
                    Text("Restaurer et envoyer")
                } footer: {
                    Text("La restauration remplace toutes les données actuelles. L'envoi passe par le menu de partage : Mail, Nextcloud, AirDrop, Fichiers…")
                }

                Section {
                    NavigationLink {
                        DeletedGamesView()
                    } label: {
                        LabeledContent("Parties supprimées", value: "\(model.read { $0.deletedGames().count })")
                    }
                } footer: {
                    Text("Une partie supprimée peut être rétablie pendant deux mois, puis elle est effacée définitivement.")
                }

                Section("À propos") {
                    LabeledContent("Version", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")
                    Link("Code source sur GitHub", destination: URL(string: "https://github.com/ccuq/chcu-score")!)
                    LabeledContent("Licence", value: "PolyForm Noncommercial 1.0.0")
                }
            }
            .disabled(working || searching)
            .overlay {
                if working || searching { ProgressView() }
            }
            .navigationTitle("Réglages")
            .confirmationDialog("Remplacer toutes les données par une sauvegarde ?",
                                isPresented: $choosingRestore, titleVisibility: .visible) {
                if let backup = iCloudBackup {
                    Button(backup.date.map { "Sauvegarde iCloud du \($0.formatted(date: .abbreviated, time: .shortened))" }
                           ?? "Sauvegarde iCloud", role: .destructive) {
                        restore(backup.url)
                    }
                }
                Button("Autre emplacement…") { importing = true }
            } message: {
                Text(iCloudBackup == nil
                     ? "Aucune sauvegarde iCloud trouvée. Vous pouvez choisir un fichier sur l'iPhone, dans iCloud Drive ou Nextcloud. Les données actuelles seront remplacées."
                     : "Les données actuelles seront remplacées.")
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
                switch result {
                case .success(let url): restore(url)
                case .failure(let e): error = e.localizedDescription
                }
            }
            .sheet(item: $sharedFile) { file in
                ActivityView(items: [file.url])
                    .presentationDetents([.medium, .large])
            }
            .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("OK", role: .cancel) {}
            }
            .errorAlert($error)
        }
    }

    private var lastBackupText: String {
        guard let last = model.lastBackup else { return "Jamais" }
        let date = last.date.formatted(date: .abbreviated, time: .shortened)
        return last.inICloud ? "\(date) · iCloud" : "\(date) · iPhone"
    }

    private func restore(_ url: URL) {
        working = true
        model.restore(from: url) { e in
            working = false
            if let e { error = e } else { message = "Sauvegarde restaurée." }
        }
    }
}

/// Parties supprimées, rétablissables jusqu'à leur effacement définitif.
struct DeletedGamesView: View {
    @Environment(AppModel.self) private var model
    @State private var error: String?

    var body: some View {
        let games = model.read { $0.deletedGames() }
        List {
            ForEach(games, id: \.id) { g in
                VStack(alignment: .leading, spacing: 3) {
                    GameRow(game: g)
                    Text("Effacée définitivement le \(eraseDate(g).formatted(date: .long, time: .omitted))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .swipeActions(edge: .trailing) {
                    Button {
                        error = model.write { _ = try $0.restoreGame(id: g.id) }
                    } label: {
                        Label("Rétablir", systemImage: "arrow.uturn.backward")
                    }
                    .tint(.green)
                }
            }
        }
        .overlay {
            if games.isEmpty {
                ContentUnavailableView("Aucune partie supprimée", systemImage: "trash",
                                       description: Text("Les parties supprimées restent ici deux mois avant d'être effacées."))
            }
        }
        .navigationTitle("Parties supprimées")
        .errorAlert($error)
    }

    private func eraseDate(_ g: Game) -> Date {
        Date(timeIntervalSince1970: TimeInterval(model.read { $0.eraseDate(g: g) }) / 1000)
    }
}

/// Fichier à partager, identifiable pour `.sheet(item:)`.
struct SharedFile: Identifiable {
    let url: URL
    var id: URL { url }
}

/// Menu de partage d'iOS (Mail, Nextcloud, AirDrop, Fichiers…).
struct ActivityView: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
