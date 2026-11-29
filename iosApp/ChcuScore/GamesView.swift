import SwiftUI
import Shared

/// Historique des parties, la plus récente en haut.
struct GamesView: View {
    @Environment(AppModel.self) private var model
    @State private var path: [String] = []
    @State private var showNew = false

    var body: some View {
        NavigationStack(path: $path) {
            let games = model.read { $0.games() }
            List {
                ForEach(games, id: \.id) { g in
                    NavigationLink(value: g.id) { GameRow(game: g) }
                }
                .onDelete { offsets in
                    for i in offsets {
                        let id = games[i].id
                        model.write { $0.removeGame(id: id) }
                    }
                }
            }
            .overlay {
                if games.isEmpty {
                    ContentUnavailableView("Aucune partie", systemImage: "flag",
                                           description: Text("Touchez + pour démarrer une partie."))
                }
            }
            .navigationTitle("Parties")
            .toolbar {
                Button { showNew = true } label: { Image(systemName: "plus") }
            }
            .navigationDestination(for: String.self) { GameView(gameId: $0) }
            .sheet(isPresented: $showNew) {
                NewGameView { id in path.append(id) }
            }
        }
    }
}

struct GameRow: View {
    @Environment(AppModel.self) private var model
    let game: Game

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(model.read { $0.gameTitle(g: game) }).font(.headline)
                Spacer()
                Text(game.date, format: .dateTime.day().month().year())
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            Text(model.read { $0.status(g: game) }).font(.subheadline)
            Text("\(game.courseName) · \(model.read { $0.formatLabel(g: game) })")
                .font(.caption).foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .padding(.vertical, 2)
    }
}
