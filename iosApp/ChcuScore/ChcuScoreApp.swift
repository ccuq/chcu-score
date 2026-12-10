import SwiftUI
import Shared

@main
struct ChcuScoreApp: App {
    @State private var model = AppModel()
    @Environment(\.scenePhase) private var scenePhase
    /// Apparence choisie dans les Réglages : 0 = automatique (réglage de l'iPhone), 1 = clair, 2 = sombre.
    @AppStorage("appearance") private var appearance = 0

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .preferredColorScheme(colorScheme)
        }
        .onChange(of: scenePhase) { _, phase in
            // Sauvegarde automatique quand on quitte l'appli.
            if phase == .background { model.backup() }
        }
    }

    private var colorScheme: ColorScheme? {
        switch appearance {
        case 1: return .light
        case 2: return .dark
        default: return nil
        }
    }
}

/// Accès aux données partagées (Kotlin). Toute lecture passe par `read`,
/// toute modification par `write`, pour que SwiftUI rafraîchisse les écrans.
@Observable
final class AppModel {
    let app: GolfApp = IosStoreKt.createGolfApp()
    private(set) var revision = 0

    func read<T>(_ body: (GolfApp) -> T) -> T {
        _ = revision
        return body(app)
    }

    /// Exécute la modification ; renvoie le message d'erreur éventuel.
    @discardableResult
    func write(_ body: (GolfApp) throws -> Void) -> String? {
        defer { revision += 1 }
        do {
            try body(app)
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    // MARK: Sauvegarde

    /// Incrémenté après chaque sauvegarde, pour rafraîchir les Réglages.
    private(set) var backupRevision = 0

    var lastBackup: (date: Date, inICloud: Bool)? {
        _ = backupRevision
        return BackupStore.shared.last
    }

    /// Sauvegarde automatique ; rien n'est écrit tant que l'appli est vide, pour ne pas écraser une sauvegarde existante.
    func backup(completion: ((String?) -> Void)? = nil) {
        guard !app.isEmpty() else {
            completion?(nil)
            return
        }
        BackupStore.shared.save(app.exportJson()) { [weak self] error in
            self?.backupRevision += 1
            completion?(error?.localizedDescription)
        }
    }

    /// Remplace toutes les données par la sauvegarde du fichier ; renvoie le message d'erreur éventuel.
    func restore(from url: URL, completion: @escaping (String?) -> Void) {
        let scoped = url.startAccessingSecurityScopedResource()
        BackupStore.shared.read(url) { [weak self] result in
            if scoped { url.stopAccessingSecurityScopedResource() }
            guard let self else { return }
            switch result {
            case .success(let text):
                completion(self.write { try $0.importJson(text: text) })
            case .failure(let error):
                completion(error.localizedDescription)
            }
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @AppStorage("welcomeDone") private var welcomeDone = false

    var body: some View {
        if !welcomeDone && model.read({ $0.isEmpty() }) {
            // Premier lancement sans données : restaurer une sauvegarde ou commencer avec une appli vide.
            WelcomeView { welcomeDone = true }
        } else {
            tabs
        }
    }

    private var tabs: some View {
        TabView {
            GamesView()
                .tabItem { Label("Parties", systemImage: "flag") }
            PlayersView()
                .tabItem { Label("Joueurs", systemImage: "person.2") }
            CoursesView()
                .tabItem { Label("Parcours", systemImage: "map") }
            SettingsView()
                .tabItem { Label("Réglages", systemImage: "gearshape") }
        }
    }
}

// MARK: - Utilitaires

extension Color {
    init(hex: String) {
        let digits = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: digits).scanHexInt64(&value)
        self.init(
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }

    var hexString: String {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(self).getRed(&r, green: &g, blue: &b, alpha: &a)
        func byte(_ v: CGFloat) -> Int { Int((min(max(v, 0), 1) * 255).rounded()) }
        return String(format: "#%02X%02X%02X", byte(r), byte(g), byte(b))
    }
}

extension Game {
    var date: Date { Date(timeIntervalSince1970: TimeInterval(createdAt) / 1000) }

    var dateText: String { date.formatted(date: .abbreviated, time: .shortened) }
}

/// Pastille de couleur d'un joueur.
struct ColorDot: View {
    let hex: String
    var body: some View {
        Circle().fill(Color(hex: hex)).frame(width: 12, height: 12)
    }
}

/// Alerte d'erreur simple, liée à un message optionnel.
extension View {
    func errorAlert(_ message: Binding<String?>) -> some View {
        alert(
            "Impossible",
            isPresented: Binding(get: { message.wrappedValue != nil }, set: { if !$0 { message.wrappedValue = nil } }),
            actions: { Button("OK", role: .cancel) {} },
            message: { Text(message.wrappedValue ?? "") }
        )
    }
}
