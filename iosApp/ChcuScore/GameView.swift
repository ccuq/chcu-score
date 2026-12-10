import SwiftUI
import Shared

/// Saisie de la partie, un écran par trou (on glisse pour changer de trou).
struct GameView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let gameId: String
    @State private var hole = -1
    @State private var showCard = false
    @State private var confirmStop = false
    @State private var editingDate = false
    @State private var error: String?

    var body: some View {
        if let g = model.read({ $0.game(id: gameId) }) {
            let count = Int(model.read { $0.holeCount(g: g) })
            VStack(spacing: 0) {
                // En match play, l'état du match s'affiche à côté du camp qui mène, sur la page du trou.
                if !model.read({ $0.isMatchPlay(g: g) }) {
                    StatusBanner(game: g)
                }
                TabView(selection: $hole) {
                    ForEach(0..<count, id: \.self) { i in
                        HoleView(game: g, hole: i, isLast: i == count - 1, onPrevious: {
                            if i > 0 { withAnimation { hole = i - 1 } }
                        }, onNext: {
                            if i < count - 1 {
                                withAnimation { hole = i + 1 }
                            } else {
                                showCard = true
                            }
                        }, onFinish: {
                            // Dernier trou : on termine la partie et on revient à la liste.
                            error = model.write { _ = try $0.stopGame(gameId: gameId) }
                            if error == nil {
                                model.backup()
                                dismiss()
                            }
                        })
                        .tag(i)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
            }
            .navigationTitle(model.read { $0.gameTitle(g: g) })
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showCard = true } label: { Image(systemName: "list.number") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            editingDate = true
                        } label: {
                            Label("Modifier la date et l'heure", systemImage: "calendar")
                        }
                        if model.read({ $0.isStopped(g: g) }) {
                            Button {
                                error = model.write { _ = try $0.resumeGame(gameId: gameId) }
                            } label: {
                                Label("Reprendre la partie", systemImage: "play.circle")
                            }
                        } else {
                            Button(role: .destructive) {
                                confirmStop = true
                            } label: {
                                Label("Terminer la partie", systemImage: "flag.checkered")
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
            .confirmationDialog("Terminer la partie maintenant ?", isPresented: $confirmStop, titleVisibility: .visible) {
                Button("Terminer la partie", role: .destructive) {
                    error = model.write { _ = try $0.stopGame(gameId: gameId) }
                    if error == nil { model.backup() }
                }
            } message: {
                Text("Le résultat sera figé aux trous déjà joués. Vous pourrez reprendre la partie depuis ce même menu.")
            }
            .sheet(isPresented: $editingDate) {
                GameDateEditor(gameId: gameId, initial: g.date)
                    .presentationDetents([.medium, .large])
            }
            .errorAlert($error)
            .sheet(isPresented: $showCard) {
                ScorecardView(gameId: gameId)
            }
            .onAppear {
                if hole < 0 { hole = Int(model.read { $0.firstIncompleteHole(g: g) }) }
            }
        } else {
            ContentUnavailableView("Partie introuvable", systemImage: "exclamationmark.triangle")
        }
    }
}

/// État du match (ou classement) et totaux, toujours visibles.
struct StatusBanner: View {
    @Environment(AppModel.self) private var model
    let game: Game

    var body: some View {
        let names = model.read { $0.sideNames(g: game) }
        let totals = model.read { $0.sideTotalTexts(g: game) }
        let isMatch = model.read { $0.isMatchPlay(g: game) }
        VStack(spacing: 2) {
            Text(model.read { $0.status(g: game) })
                .font(.headline)
                .multilineTextAlignment(.center)
            if isMatch && !totals.allSatisfy(\.isEmpty) {
                Text(zip(names, totals).map { "\($0) \($1)" }.joined(separator: "  ·  "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .padding(.horizontal)
        .background(.thinMaterial)
    }
}

struct HoleView: View {
    @Environment(AppModel.self) private var model
    let game: Game
    let hole: Int
    let isLast: Bool
    let onPrevious: () -> Void
    let onNext: () -> Void
    let onFinish: () -> Void
    @State private var error: String?

    private var h: Int32 { Int32(hole) }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                VStack(spacing: 4) {
                    Text(model.read { $0.holeTitle(g: game, hole: h) })
                        .font(.largeTitle.bold())
                    Text(model.read { $0.holeSubtitle(g: game, hole: h) })
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    let remaining = model.read { $0.remainingText(g: game) }
                    if !remaining.isEmpty {
                        Text(remaining)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.top)

                let stopped = model.read { $0.isStopped(g: game) }
                Group {
                    if model.read({ $0.isResultOnly(g: game) }) {
                        resultButtons
                    } else {
                        strokeRows
                    }
                }
                .disabled(stopped)
                .opacity(stopped ? 0.5 : 1)
                if stopped {
                    Label("Partie terminée", systemImage: "flag.checkered")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Text(model.read { $0.holeResultText(g: game, hole: h) })
                    .font(.headline)
                    .frame(minHeight: 24)

                HStack(spacing: 12) {
                    if hole > 0 {
                        Button(action: onPrevious) {
                            Label("Trou précédent", systemImage: "arrow.left")
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.large)
                    }
                    Button(action: onNext) {
                        Label(isLast ? "Carte de score" : "Trou suivant",
                              systemImage: isLast ? "list.number" : "arrow.right")
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                }

                let decided = model.read { $0.isMatchDecided(g: game) }
                if (isLast || decided) && !model.read({ $0.isStopped(g: game) }) {
                    Button(action: onFinish) {
                        Label("Terminer la partie", systemImage: "flag.checkered")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    if decided && !isLast {
                        Text("Le match est joué. Vous pouvez aussi continuer pour noter les coups des trous restants.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                }
            }
            .padding()
        }
        .errorAlert($error)
    }

    // MARK: Saisie au nombre de coups

    private var strokeRows: some View {
        let labels = model.read { $0.ballLabels(g: game) }
        let colors = model.read { $0.ballColors(g: game) }
        let par = Int(model.read { $0.holePar(g: game, hole: h) })
        let ballSides = model.read { $0.ballSides(g: game) }.map { Int($0.intValue) }
        let leads = model.read { $0.sideLeadTexts(g: game) }
        let leader = Int(model.read { $0.leadingSide(g: game) })
        return VStack(spacing: 12) {
            ForEach(labels.indices, id: \.self) { b in
                StrokeRow(
                    label: labels[b],
                    colorHex: colors[b],
                    value: Int(model.read { $0.scoreValue(g: game, ball: Int32(b), hole: h) }),
                    par: par,
                    lead: leads.indices.contains(ballSides[b]) ? leads[ballSides[b]] : "",
                    isLeading: leader == ballSides[b]
                ) { newValue in
                    error = model.write {
                        _ = try $0.setScore(gameId: game.id, ball: Int32(b), hole: h, value: Int32(newValue))
                    }
                }
            }
        }
    }

    // MARK: Saisie au résultat du trou

    private var resultButtons: some View {
        let names = model.read { $0.sideNames(g: game) }
        let current = Int(model.read { $0.outcomeValue(g: game, hole: h) })
        let leads = model.read { $0.sideLeadTexts(g: game) }
        let leader = Int(model.read { $0.leadingSide(g: game) })
        return VStack(spacing: 12) {
            outcomeButton(names[0], value: 0, current: current, lead: leads[0], isLeading: leader == 0)
            outcomeButton("Trou partagé", value: 2, current: current)
            outcomeButton(names[1], value: 1, current: current, lead: leads[1], isLeading: leader == 1)
        }
    }

    /// Bouton de résultat du trou ; à côté du nom du camp, l'état du match (« 2 Up », « = »).
    private func outcomeButton(_ title: String, value: Int, current: Int, lead: String = "", isLeading: Bool = false) -> some View {
        let selected = current == value
        return Button {
            error = model.write {
                _ = try $0.setOutcome(gameId: game.id, hole: h, value: Int32(selected ? -1 : value))
            }
        } label: {
            HStack {
                Text(title).font(.title3.bold())
                if !lead.isEmpty {
                    LeadBadge(text: lead, isLeading: isLeading)
                }
                Spacer()
                if selected { Image(systemName: "checkmark.circle.fill") }
            }
            .padding()
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .tint(selected ? .green : .secondary)
        .overlay {
            if isLeading {
                RoundedRectangle(cornerRadius: 12).stroke(Color.leadHighlight, lineWidth: 2)
            }
        }
        .sensoryFeedback(.selection, trigger: selected)
    }
}

/// État du match à côté du nom d'un camp : « 2 Up » en vert pour le camp qui mène, « = » en cas d'égalité.
struct LeadBadge: View {
    let text: String
    let isLeading: Bool

    var body: some View {
        Text(text)
            .font(.headline.bold())
            .monospacedDigit()
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .foregroundStyle(isLeading ? Color.leadHighlight : Color.secondary)
            .background(Capsule().fill(isLeading ? Color.leadHighlight.opacity(0.18) : Color.secondary.opacity(0.12)))
    }
}

extension Color {
    /// Vert de mise en évidence du camp qui mène, lisible en mode clair comme en mode sombre.
    static let leadHighlight = Color(.systemGreen)
}

/// Une balle : − / coups / +. Toucher « – » inscrit le par.
struct StrokeRow: View {
    let label: String
    let colorHex: String
    let value: Int
    let par: Int
    /// État du match à côté du camp (« 2 Up », « = »), vide sinon.
    let lead: String
    /// Vrai si le camp de cette balle mène le match : la case est mise en évidence.
    let isLeading: Bool
    let onChange: (Int) -> Void

    private var reference: Int { par > 0 ? par : 3 }

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                ColorDot(hex: colorHex)
                Text(label).font(.headline)
                if !lead.isEmpty {
                    LeadBadge(text: lead, isLeading: isLeading)
                }
            }
            HStack(spacing: 28) {
                stepButton("minus") {
                    if value == 0 { onChange(max(reference - 1, 1)) }
                    else { onChange(value > 1 ? value - 1 : 0) }   // sous 1 : on efface
                }
                Text(value == 0 ? "–" : "\(value)")
                    .font(.system(size: 56, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(color)
                    .frame(minWidth: 80)
                    .contentShape(Rectangle())
                    .onTapGesture { if value == 0 { onChange(reference) } }
                stepButton("plus") {
                    onChange(value == 0 ? reference : value + 1)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background {
            if isLeading {
                RoundedRectangle(cornerRadius: 18).fill(Color.leadHighlight.opacity(0.15))
            } else {
                RoundedRectangle(cornerRadius: 18).fill(.fill.tertiary)
            }
        }
        .overlay {
            if isLeading {
                RoundedRectangle(cornerRadius: 18).stroke(Color.leadHighlight, lineWidth: 2)
            }
        }
        .sensoryFeedback(.selection, trigger: value)
    }

    private func stepButton(_ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.title.bold())
                .frame(width: 52, height: 52)
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.circle)
    }

    private var color: Color {
        guard value > 0 else { return .secondary }
        if value == 1 { return .purple }
        guard par > 0 else { return .primary }
        switch value - par {
        case ..<0: return .green
        case 0: return .primary
        case 1: return .orange
        default: return .red
        }
    }
}

/// Modification de la date et de l'heure d'une partie.
struct GameDateEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let gameId: String
    @State private var date: Date
    @State private var error: String?

    init(gameId: String, initial: Date) {
        self.gameId = gameId
        _date = State(initialValue: initial)
    }

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("Date et heure", selection: $date)
                    .datePickerStyle(.graphical)
            }
            .navigationTitle("Date de la partie")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") {
                        error = model.write {
                            _ = try $0.setGameDate(gameId: gameId, playedAt: Int64(date.timeIntervalSince1970 * 1000))
                        }
                        if error == nil { dismiss() }
                    }
                }
            }
            .errorAlert($error)
        }
    }
}
