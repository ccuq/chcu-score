import SwiftUI
import Shared

struct PlayersView: View {
    @Environment(AppModel.self) private var model
    @State private var editing: PlayerEdit?
    /// Largeur de la colonne des codes, qui suit la taille de texte choisie dans iOS.
    @ScaledMetric(relativeTo: .headline) private var codeWidth: CGFloat = 64

    var body: some View {
        NavigationStack {
            let players = model.read { $0.players() }
            List {
                ForEach(players, id: \.id) { p in
                    Button {
                        editing = PlayerEdit(player: p)
                    } label: {
                        HStack(spacing: 12) {
                            ColorDot(hex: p.colorHex)
                            Text(p.code)
                                .font(.headline.monospaced())
                                .lineLimit(1)
                                .fixedSize()
                                .frame(minWidth: codeWidth, alignment: .leading)
                            Text(model.read { $0.fullName(p: p) })
                            Spacer()
                            let index = model.read { $0.indexText(p: p) }
                            if !index.isEmpty {
                                Text(index).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .tint(.primary)
                }
                .onDelete { offsets in
                    for i in offsets {
                        let id = players[i].id
                        model.write { $0.removePlayer(id: id) }
                    }
                }
            }
            .overlay {
                if players.isEmpty {
                    ContentUnavailableView("Aucun joueur", systemImage: "person.2",
                                           description: Text("Touchez + pour ajouter un joueur."))
                }
            }
            .navigationTitle("Joueurs")
            .toolbar {
                Button { editing = PlayerEdit(player: nil) } label: { Image(systemName: "plus") }
            }
            .sheet(item: $editing) { edit in
                PlayerForm(player: edit.player)
            }
        }
    }
}

struct PlayerEdit: Identifiable {
    let id = UUID()
    let player: Player?
}

struct PlayerForm: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let player: Player?

    @State private var firstName = ""
    @State private var lastName = ""
    @State private var code = ""
    /// Dernier code proposé automatiquement ; s'il a été modifié à la main, on n'y touche plus.
    @State private var proposed = ""
    @State private var index = ""
    @State private var color = Color(hex: "#2E7D32")
    @State private var email = ""
    @State private var phone = ""
    @State private var error: String?

    private var playerId: String { player?.id ?? "" }

    var body: some View {
        NavigationStack {
            Form {
                Section("Identité") {
                    TextField("Prénom", text: $firstName)
                        .textContentType(.givenName)
                    TextField("Nom", text: $lastName)
                        .textContentType(.familyName)
                }
                Section {
                    TextField("Code", text: $code)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .font(.body.monospaced())
                        .onChange(of: code) { _, new in
                            let upper = new.uppercased()
                            if upper != new { code = upper }
                        }
                    let problem = code.isEmpty ? "" : model.read { $0.checkCode(code: code, exceptId: playerId) }
                    if !problem.isEmpty {
                        Text(problem).font(.footnote).foregroundStyle(.red)
                    }
                } header: {
                    Text("Code (2 à 4 lettres)")
                } footer: {
                    Text("Proposé à partir du prénom et du nom ; modifiable.")
                }
                Section("Jeu") {
                    TextField("Index", text: $index)
                        .keyboardType(.decimalPad)
                    ColorPicker("Couleur", selection: $color, supportsOpacity: false)
                }
                Section {
                    TextField("E-mail", text: $email)
                        .keyboardType(.emailAddress)
                        .textContentType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Téléphone", text: $phone)
                        .keyboardType(.phonePad)
                        .textContentType(.telephoneNumber)
                } header: {
                    Text("Coordonnées (facultatif)")
                } footer: {
                    Text("Servent à envoyer le résultat en fin de partie.")
                }
            }
            .navigationTitle(player == nil ? "Nouveau joueur" : "Joueur")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer", action: save)
                        .disabled(firstName.trimmingCharacters(in: .whitespaces).isEmpty
                                  && lastName.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear(perform: load)
            .onChange(of: firstName) { proposeIfNeeded() }
            .onChange(of: lastName) { proposeIfNeeded() }
            .errorAlert($error)
        }
    }

    private func load() {
        guard let p = player else { return }
        firstName = p.firstName
        lastName = p.lastName
        code = p.code
        index = model.read { $0.indexText(p: p) }
        color = Color(hex: p.colorHex)
        email = p.email ?? ""
        phone = p.phone ?? ""
    }

    /// Propose un code tant que l'utilisateur ne l'a pas saisi lui-même.
    private func proposeIfNeeded() {
        guard code.isEmpty || code == proposed else { return }
        proposed = model.read { $0.proposeCode(firstName: firstName, lastName: lastName, exceptId: playerId) }
        code = proposed
    }

    private func save() {
        error = model.write {
            _ = try $0.savePlayer(
                id: playerId, firstName: firstName, lastName: lastName, code: code,
                indexText: index, colorHex: color.hexString, email: email, phone: phone
            )
        }
        if error == nil { dismiss() }
    }
}
