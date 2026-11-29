import SwiftUI
import Shared

/// Création d'une partie : parcours, composition, joueurs et formule.
struct NewGameView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var onStart: (String) -> Void

    @State private var courseId = ""
    // Boucles de 9 trous : deux sélecteurs ; 18 trous : un choix dans la liste.
    @State private var firstLoop = ""
    @State private var secondLoop = ""          // "" = rien
    @State private var choiceIndex = 0
    @State private var startHole = 1
    @State private var matchPlay = true
    /// Camp de chaque joueur : 0 = absent, 1 = camp A, 2 = camp B (match play) ; 1 = joue (stroke play).
    @State private var sides: [String: Int] = [:]
    @State private var pairFormat: Int32 = 1
    @State private var resultOnly = false
    @State private var playedAt = Date()
    @State private var error: String?

    private var course: Course? { model.read { $0.course(id: courseId) } }

    private var tours: [String] {
        guard let c = course else { return [] }
        if model.read({ $0.usesLoopSelectors(c: c) }) {
            return secondLoop.isEmpty ? [firstLoop] : [firstLoop, secondLoop]
        }
        let choices = model.read { $0.roundChoices(c: c) }
        return choices.indices.contains(choiceIndex) ? choices[choiceIndex].tours : []
    }

    private func members(_ side: Int) -> [String] {
        let order = model.read { $0.players() }.map(\.id)
        return order.filter { sides[$0] == side }
    }

    private var hasPair: Bool { matchPlay && (members(1).count == 2 || members(2).count == 2) }

    private var problem: String? {
        if course == nil { return "Choisissez un parcours." }
        if matchPlay {
            let a = members(1).count, b = members(2).count
            if a == 0 || b == 0 { return "Placez au moins un joueur dans chaque camp." }
            if a > 2 || b > 2 { return "Un camp compte au plus deux joueurs." }
        } else {
            let n = members(1).count
            if n == 0 { return "Choisissez au moins un joueur." }
            if n > 4 { return "Une partie compte au plus quatre joueurs." }
        }
        return nil
    }

    var body: some View {
        NavigationStack {
            let courses = model.read { $0.courses() }
            let players = model.read { $0.players() }
            Form {
                if courses.isEmpty || players.isEmpty {
                    Section {
                        Text("Créez d'abord au moins un parcours et un joueur, dans les onglets Parcours et Joueurs.")
                            .foregroundStyle(.secondary)
                    }
                } else {
                    courseSection(courses)
                    formatSection
                    playersSection(players)
                    if hasPair {
                        Section("Formule des équipes") {
                            Picker("Formule", selection: $pairFormat) {
                                Text("Scramble").tag(Int32(1))
                                Text("Meilleure balle").tag(Int32(2))
                                Text("Foursome").tag(Int32(3))
                            }
                            .pickerStyle(.segmented)
                        }
                    }
                    if let problem {
                        Section { Text(problem).foregroundStyle(.secondary) }
                    }
                }
            }
            .navigationTitle("Nouvelle partie")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Commencer", action: start).disabled(problem != nil)
                }
            }
            .onAppear {
                if courseId.isEmpty, let first = courses.first { selectCourse(first) }
            }
            .errorAlert($error)
        }
    }

    // MARK: Sections

    @ViewBuilder
    private func courseSection(_ courses: [Course]) -> some View {
        Section("Parcours") {
            DatePicker("Date et heure", selection: $playedAt, in: ...Date().addingTimeInterval(86_400 * 30))
            if courses.count > 1 {
                Picker("Parcours", selection: Binding(get: { courseId }, set: { id in
                    if let c = courses.first(where: { $0.id == id }) { selectCourse(c) }
                })) {
                    ForEach(courses, id: \.id) { Text($0.name).tag($0.id) }
                }
            } else if let c = courses.first {
                LabeledContent("Parcours", value: c.name)
            }
            if let c = course {
                if model.read({ $0.usesLoopSelectors(c: c) }) {
                    Picker("Premier tour", selection: $firstLoop) {
                        ForEach(c.loops, id: \.id) { Text($0.name).tag($0.id) }
                    }
                    Picker("Second tour", selection: $secondLoop) {
                        Text("Rien").tag("")
                        ForEach(c.loops, id: \.id) { Text($0.name).tag($0.id) }
                    }
                } else {
                    let choices = model.read { $0.roundChoices(c: c) }
                    Picker("Partie", selection: $choiceIndex) {
                        ForEach(choices.indices, id: \.self) { Text(choices[$0].label).tag($0) }
                    }
                }
                let options = model.read { $0.startHoleOptions(courseId: courseId, tours: tours) }.map { Int($0.intValue) }
                Picker("Trou de départ", selection: $startHole) {
                    ForEach(options, id: \.self) { Text("Trou \($0)").tag($0) }
                }
                .onChange(of: options) { _, new in
                    if !new.contains(startHole) { startHole = new.first ?? 1 }
                }
                .onChange(of: tours.first ?? "") { _, _ in
                    // Nouveau premier tour : on repart de son premier trou (10 pour « retour puis aller »).
                    startHole = Int(model.read { $0.defaultStartHole(courseId: courseId, tours: tours) })
                }
            }
        }
    }

    private var formatSection: some View {
        Section {
            Picker("Formule", selection: $matchPlay) {
                Text("Match play").tag(true)
                Text("Stroke play").tag(false)
            }
            .pickerStyle(.segmented)
            .onChange(of: matchPlay) { _, _ in sides = [:] }
            if matchPlay {
                Toggle("Noter seulement le résultat du trou", isOn: $resultOnly)
            }
        } footer: {
            Text(matchPlay
                 ? "Deux camps d'un ou deux joueurs. En notant seulement le résultat, il n'y a pas de total de coups."
                 : "Chacun pour soi, de 1 à 4 joueurs, classement aux coups.")
        }
    }

    private func playersSection(_ players: [Player]) -> some View {
        Section(matchPlay ? "Camps" : "Joueurs") {
            ForEach(players, id: \.id) { p in
                HStack {
                    ColorDot(hex: p.colorHex)
                    Text(p.code).font(.body.monospaced())
                    Spacer()
                    if matchPlay {
                        Picker("", selection: Binding(get: { sides[p.id] ?? 0 }, set: { sides[p.id] = $0 })) {
                            Text("–").tag(0)
                            Text("A").tag(1)
                            Text("B").tag(2)
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 140)
                    } else {
                        Toggle("", isOn: Binding(get: { sides[p.id] == 1 }, set: { sides[p.id] = $0 ? 1 : 0 }))
                            .labelsHidden()
                    }
                }
            }
        }
    }

    // MARK: Actions

    private func selectCourse(_ c: Course) {
        courseId = c.id
        firstLoop = c.loops.first?.id ?? ""
        secondLoop = c.loops.count > 1 ? c.loops[1].id : ""
        choiceIndex = 0
        startHole = Int(c.loops.first?.holes.map(\.number).min() ?? 1)
    }

    private func start() {
        var newId: String?
        error = model.write { app in
            let g = try app.startGame(
                courseId: courseId, tours: tours, startHole: Int32(startHole), matchPlay: matchPlay,
                sideA: members(1), sideB: matchPlay ? members(2) : [],
                pairFormat: hasPair ? pairFormat : 0, resultOnly: matchPlay && resultOnly,
                playedAt: Int64(playedAt.timeIntervalSince1970 * 1000)
            )
            newId = g.id
        }
        if let newId {
            dismiss()
            onStart(newId)
        }
    }
}
