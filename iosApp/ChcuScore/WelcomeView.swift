import SwiftUI
import UniformTypeIdentifiers

/// Accueil du premier lancement, quand l'appli est vide : restaurer la sauvegarde iCloud,
/// choisir un fichier ailleurs (téléphone, iCloud Drive, Nextcloud…) ou commencer avec une appli vide.
struct WelcomeView: View {
    @Environment(AppModel.self) private var model
    let onDone: () -> Void

    @State private var searching = true
    @State private var found: BackupStore.Found?
    @State private var importing = false
    @State private var restoring = false
    @State private var error: String?

    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "flag.checkered")
                .font(.system(size: 56))
                .foregroundStyle(.green)
            Text("Bienvenue dans CHCU Score")
                .font(.title2.bold())
            Text("Vous pouvez retrouver vos joueurs, parcours et parties à partir d'une sauvegarde, ou commencer avec une appli vide.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Spacer()

            VStack(spacing: 12) {
                if searching {
                    ProgressView("Recherche d'une sauvegarde iCloud…")
                        .padding(.bottom, 8)
                } else if let found {
                    Button {
                        restore(found.url)
                    } label: {
                        VStack(spacing: 2) {
                            Text("Restaurer la sauvegarde iCloud")
                            if let date = found.date {
                                Text("du \(date.formatted(date: .long, time: .shortened))")
                                    .font(.caption)
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                }

                Button {
                    importing = true
                } label: {
                    Text("Choisir un fichier ailleurs…")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)

                Button("Commencer avec une appli vide", action: onDone)
                    .padding(.top, 4)
            }
            .disabled(restoring)
            .overlay {
                if restoring { ProgressView() }
            }
        }
        .padding(24)
        .onAppear {
            BackupStore.shared.findICloudBackup(attempts: 10) { result in
                found = result
                searching = false
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url): restore(url)
            case .failure(let e): error = e.localizedDescription
            }
        }
        .errorAlert($error)
    }

    private func restore(_ url: URL) {
        restoring = true
        model.restore(from: url) { message in
            restoring = false
            if let message {
                error = message
            } else {
                onDone()
            }
        }
    }
}
