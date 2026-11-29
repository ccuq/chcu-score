import SwiftUI
import Shared

struct CoursesView: View {
    @Environment(AppModel.self) private var model
    @State private var editing: CourseEdit?
    @State private var showKindChoice = false

    var body: some View {
        NavigationStack {
            let courses = model.read { $0.courses() }
            List {
                ForEach(courses, id: \.id) { c in
                    Button {
                        editing = CourseEdit(draft: model.read { $0.editCourseDraft(c: c) })
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(c.name).font(.headline)
                            Text(model.read { $0.courseSummary(c: c) })
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    .tint(.primary)
                }
                .onDelete { offsets in
                    for i in offsets {
                        let id = courses[i].id
                        model.write { $0.removeCourse(id: id) }
                    }
                }
            }
            .overlay {
                if courses.isEmpty {
                    ContentUnavailableView("Aucun parcours", systemImage: "map",
                                           description: Text("Touchez + pour créer votre parcours."))
                }
            }
            .navigationTitle("Parcours")
            .toolbar {
                Button { showKindChoice = true } label: { Image(systemName: "plus") }
            }
            .confirmationDialog("Type de parcours", isPresented: $showKindChoice, titleVisibility: .visible) {
                Button("Boucles de 9 trous") { newCourse(kind: 0) }
                Button("18 trous") { newCourse(kind: 1) }
            }
            .sheet(item: $editing) { edit in
                CourseForm(draft: edit.draft)
            }
        }
    }

    private func newCourse(kind: Int32) {
        editing = CourseEdit(draft: model.read { $0.createCourseDraft(kind: kind, name: "") })
    }
}

struct CourseEdit: Identifiable {
    let id = UUID()
    let draft: CourseDraft
}

struct CourseForm: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let draft: CourseDraft

    /// Le brouillon est un objet Kotlin : ce compteur force le rafraîchissement après chaque saisie.
    @State private var tick = 0
    @State private var error: String?

    private func bind<T>(_ get: @escaping () -> T, _ set: @escaping (T) -> Void) -> Binding<T> {
        Binding(get: { _ = tick; return get() }, set: { set($0); tick += 1 })
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Parcours") {
                    TextField("Nom", text: bind({ draft.name }, { draft.name = $0 }))
                    if draft.kind == 1 {
                        ratingFields(slope: bind({ draft.slope18Text }, { draft.slope18Text = $0 }),
                                     sss: bind({ draft.sss18Text }, { draft.sss18Text = $0 }),
                                     label: "18 trous")
                    }
                }
                let loops: [LoopDraft] = { _ = tick; return draft.loops }()
                ForEach(loops.indices, id: \.self) { i in
                    loopSection(loops[i], index: i, count: loops.count)
                }
                if draft.kind == 0 {
                    Section {
                        Button {
                            model.read { $0.addLoop(d: draft) }
                            tick += 1
                        } label: {
                            Label("Ajouter une boucle de 9 trous", systemImage: "plus.circle")
                        }
                    } footer: {
                        Text("Une boucle par couleur de départ (Rouge, Jaune, Blanc…). On choisit les boucles jouées au moment de créer la partie.")
                    }
                }
                let errors = model.read { app -> [String] in
                    _ = tick
                    return app.draftErrors(d: draft)
                }
                if !errors.isEmpty {
                    Section("À corriger") {
                        ForEach(errors, id: \.self) { Text($0).foregroundStyle(.red) }
                    }
                }
            }
            .navigationTitle(draft.id.isEmpty ? "Nouveau parcours" : "Parcours")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer", action: save)
                }
            }
            .errorAlert($error)
        }
    }

    private func loopSection(_ loop: LoopDraft, index: Int, count: Int) -> some View {
        let maxIndex = Int(model.read { $0.maxStrokeIndex(d: draft) })
        let kind = draft.kind
        return Section {
            if kind == 0 {
                HStack {
                    TextField("Nom de la boucle", text: bind({ loop.name }, { loop.name = $0 }))
                        .font(.headline)
                    if count > 1 {
                        Button(role: .destructive) {
                            model.read { $0.removeLoop(d: draft, index: Int32(index)) }
                            tick += 1
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }
            ratingFields(slope: bind({ loop.slopeText }, { loop.slopeText = $0 }),
                         sss: bind({ loop.sssText }, { loop.sssText = $0 }),
                         label: model.read { $0.loopRatingLabel(d: draft, index: Int32(index)) })
            HStack {
                Text("Trou").frame(width: 44, alignment: .leading)
                Spacer()
                Text("Par").frame(width: 110)
                Text("HCP").frame(width: 110)
            }
            .font(.caption.bold())
            .foregroundStyle(.secondary)
            ForEach(loop.holes, id: \.number) { hole in
                HStack {
                    Text("\(hole.number)").frame(width: 44, alignment: .leading).monospacedDigit()
                    Spacer()
                    MiniStepper(value: bind({ Int(hole.par) }, { hole.par = Int32($0) }), range: 0...6, zeroText: "–")
                        .frame(width: 110)
                    MiniStepper(value: bind({ Int(hole.strokeIndex) }, { hole.strokeIndex = Int32($0) }), range: 1...maxIndex)
                        .frame(width: 110)
                }
            }
        } header: {
            Text(kind == 0 ? "Boucle \(index + 1)" : loop.name)
        } footer: {
            Text(kind == 0
                 ? "Par facultatif (« – » = non renseigné). Classement HCP de 1 à 9, unique dans la boucle."
                 : "Par facultatif (« – » = non renseigné). Classement HCP de 1 à 18, unique sur le parcours.")
        }
    }

    @ViewBuilder
    private func ratingFields(slope: Binding<String>, sss: Binding<String>, label: String) -> some View {
        let suffix = label.isEmpty ? "" : " \(label)"
        HStack {
            TextField("Slope\(suffix)", text: slope).keyboardType(.numberPad)
            TextField("SSS\(suffix)", text: sss).keyboardType(.decimalPad)
        }
    }

    private func save() {
        error = model.write { _ = try $0.saveCourse(d: draft) }
        if error == nil { dismiss() }
    }
}

/// Petit sélecteur − valeur + pour les lignes de tableau.
struct MiniStepper: View {
    @Binding var value: Int
    let range: ClosedRange<Int>
    var zeroText: String? = nil

    var body: some View {
        HStack(spacing: 8) {
            Button { if value > range.lowerBound { value -= 1 } } label: { Image(systemName: "minus.circle") }
                .disabled(value <= range.lowerBound)
            Text(value == 0 && zeroText != nil ? zeroText! : "\(value)")
                .monospacedDigit()
                .frame(minWidth: 24)
            Button { if value < range.upperBound { value += 1 } } label: { Image(systemName: "plus.circle") }
                .disabled(value >= range.upperBound)
        }
        .buttonStyle(.borderless)
        .font(.title3)
    }
}
