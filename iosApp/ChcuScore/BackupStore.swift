import Foundation
import UIKit

/// Sauvegarde automatique dans le dossier iCloud Drive de l'appli (« CHCU Score » dans Fichiers).
/// Un seul fichier, remplacé à chaque sauvegarde. Sans iCloud, il reste dans le dossier de l'appli sur l'iPhone.
final class BackupStore {
    static let shared = BackupStore()

    static let fileName = "chcu-score.json"
    private static let containerId = "iCloud.fr.chcu.chcuscore"
    private static let lastDateKey = "backup.lastDate"
    private static let lastInICloudKey = "backup.lastInICloud"

    /// Sauvegarde trouvée sur iCloud ; la date peut manquer si le fichier n'est pas encore téléchargé.
    struct Found {
        let url: URL
        let date: Date?
    }

    private let queue = DispatchQueue(label: "fr.chcu.chcuscore.backup", qos: .utility)

    /// Vrai si un compte iCloud est connecté sur l'iPhone.
    var iCloudAvailable: Bool { FileManager.default.ubiquityIdentityToken != nil }

    /// Date de la dernière sauvegarde réussie, et si elle est partie sur iCloud.
    var last: (date: Date, inICloud: Bool)? {
        guard let date = UserDefaults.standard.object(forKey: Self.lastDateKey) as? Date else { return nil }
        return (date, UserDefaults.standard.bool(forKey: Self.lastInICloudKey))
    }

    // MARK: - Écriture

    /// Écrit la sauvegarde sans bloquer l'écran ; `completion` est appelé sur le fil principal avec l'erreur éventuelle.
    func save(_ json: String, completion: ((Error?) -> Void)? = nil) {
        // Laisse le temps d'écrire si l'appli passe en arrière-plan.
        let app = UIApplication.shared
        var task = UIBackgroundTaskIdentifier.invalid
        task = app.beginBackgroundTask(withName: "Sauvegarde") {
            app.endBackgroundTask(task)
            task = .invalid
        }
        queue.async {
            var error: Error?
            var inICloud = false
            do {
                let folder: URL
                if let cloud = self.iCloudFolder() {
                    folder = cloud
                    inICloud = true
                } else {
                    folder = self.localFolder()
                }
                try self.write(Data(json.utf8), to: folder.appendingPathComponent(Self.fileName))
            } catch let e {
                error = e
            }
            DispatchQueue.main.async {
                if error == nil {
                    UserDefaults.standard.set(Date(), forKey: Self.lastDateKey)
                    UserDefaults.standard.set(inICloud, forKey: Self.lastInICloudKey)
                }
                completion?(error)
                if task != .invalid {
                    app.endBackgroundTask(task)
                    task = .invalid
                }
            }
        }
    }

    /// Écriture coordonnée avec iCloud, en un bloc : une coupure laisse l'ancien fichier intact.
    private func write(_ data: Data, to url: URL) throws {
        var coordinationError: NSError?
        var writeError: Error?
        NSFileCoordinator().coordinate(writingItemAt: url, options: .forReplacing, error: &coordinationError) { target in
            do {
                try data.write(to: target, options: .atomic)
            } catch {
                writeError = error
            }
        }
        if let e = coordinationError ?? writeError { throw e }
    }

    // MARK: - Lecture

    /// Cherche la sauvegarde iCloud. Sur un nouveau téléphone, iCloud peut mettre quelques secondes
    /// à faire apparaître le fichier : on réessaie `attempts` fois, toutes les demi-secondes.
    func findICloudBackup(attempts: Int = 1, completion: @escaping (Found?) -> Void) {
        queue.async {
            var found: Found?
            if let folder = self.iCloudFolder() {
                let url = folder.appendingPathComponent(Self.fileName)
                for attempt in 0..<max(attempts, 1) {
                    if attempt > 0 { Thread.sleep(forTimeInterval: 0.5) }
                    if let f = self.lookup(url, in: folder) {
                        found = f
                        break
                    }
                }
            }
            DispatchQueue.main.async { completion(found) }
        }
    }

    private func lookup(_ url: URL, in folder: URL) -> Found? {
        let fm = FileManager.default
        // Fichier pas encore téléchargé : iCloud le représente par « .chcu-score.json.icloud ».
        let placeholder = folder.appendingPathComponent(".\(Self.fileName).icloud")
        guard fm.fileExists(atPath: url.path) || fm.fileExists(atPath: placeholder.path) else { return nil }
        try? fm.startDownloadingUbiquitousItem(at: url)
        let date = try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
        return Found(url: url, date: date)
    }

    /// Lit un fichier de sauvegarde (iCloud, téléphone, Nextcloud…), en le téléchargeant si besoin.
    /// `completion` est appelé sur le fil principal.
    func read(_ url: URL, completion: @escaping (Result<String, Error>) -> Void) {
        queue.async {
            var coordinationError: NSError?
            var result: Result<String, Error> = .failure(CocoaError(.fileReadUnknown))
            NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinationError) { source in
                do {
                    result = .success(try String(contentsOf: source, encoding: .utf8))
                } catch {
                    result = .failure(error)
                }
            }
            if let e = coordinationError { result = .failure(e) }
            DispatchQueue.main.async { completion(result) }
        }
    }

    // MARK: - Dossiers

    /// Dossier « Documents » du conteneur iCloud (visible dans Fichiers), ou nil sans iCloud Drive.
    /// À appeler hors du fil principal.
    private func iCloudFolder() -> URL? {
        guard iCloudAvailable,
              let root = FileManager.default.url(forUbiquityContainerIdentifier: Self.containerId) else { return nil }
        let folder = root.appendingPathComponent("Documents", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    private func localFolder() -> URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    // MARK: - Envoi

    /// Copie datée de la sauvegarde, à envoyer par le menu de partage (Mail, Nextcloud, AirDrop…).
    func shareableFile(_ json: String) throws -> URL {
        let day = Date().formatted(.iso8601.year().month().day())
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("chcu-score-\(day).json")
        try Data(json.utf8).write(to: url, options: .atomic)
        return url
    }
}
