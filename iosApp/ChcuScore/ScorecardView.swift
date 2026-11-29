import SwiftUI
import MessageUI
import Shared

/// Carte de score et envoi du résultat.
struct ScorecardView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let gameId: String
    @State private var composer: Composer?

    enum Composer: Identifiable {
        case mail, message
        var id: Self { self }
    }

    var body: some View {
        NavigationStack {
            Group {
                if let g = model.read({ $0.game(id: gameId) }) {
                    ScrollView {
                        ScorecardContent(game: g)
                            .padding()
                    }
                    .toolbar { shareMenu(g) }
                    .sheet(item: $composer) { kind in
                        composerView(kind, game: g)
                            .ignoresSafeArea()
                    }
                }
            }
            .navigationTitle("Carte de score")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("OK") { dismiss() }
                }
            }
        }
    }

    // MARK: Partage

    @ToolbarContentBuilder
    private func shareMenu(_ g: Game) -> some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            let emails = model.read { $0.emailsOf(g: g) }
            let phones = model.read { $0.phonesOf(g: g) }
            Menu {
                if MFMailComposeViewController.canSendMail() {
                    Button { composer = .mail } label: {
                        Label(emails.isEmpty ? "Par mail" : "Par mail aux joueurs", systemImage: "envelope")
                    }
                }
                if MFMessageComposeViewController.canSendText() {
                    Button { composer = .message } label: {
                        Label(phones.isEmpty ? "Par message" : "Par message aux joueurs", systemImage: "message")
                    }
                }
                if let image = renderImage(g) {
                    ShareLink(item: Image(uiImage: image), message: Text(shareText(g)),
                              preview: SharePreview("Carte de score", image: Image(uiImage: image))) {
                        Label("Autre…", systemImage: "square.and.arrow.up")
                    }
                } else {
                    ShareLink(item: shareText(g)) { Label("Autre…", systemImage: "square.and.arrow.up") }
                }
            } label: {
                Image(systemName: "square.and.arrow.up")
            }
        }
    }

    @ViewBuilder
    private func composerView(_ kind: Composer, game g: Game) -> some View {
        let text = shareText(g)
        let image = renderImage(g)?.pngData()
        let subject = "CHCU Score – \(model.read { $0.gameTitle(g: g) })"
        switch kind {
        case .mail:
            MailComposer(recipients: model.read { $0.emailsOf(g: g) }, subject: subject,
                         body: text, image: image) { composer = nil }
        case .message:
            MessageComposer(recipients: model.read { $0.phonesOf(g: g) }, body: text,
                            image: image) { composer = nil }
        }
    }

    private func shareText(_ g: Game) -> String {
        model.read { $0.shareText(g: g, dateText: g.dateText) }
    }

    @MainActor
    private func renderImage(_ g: Game) -> UIImage? {
        let content = ScorecardContent(game: g)
            .padding()
            .frame(width: 390)
            .background(Color(.systemBackground))
            .environment(model)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 3
        return renderer.uiImage
    }
}

/// Contenu de la carte, réutilisé pour l'image envoyée.
struct ScorecardContent: View {
    @Environment(AppModel.self) private var model
    let game: Game

    var body: some View {
        let columns = model.read { $0.cardColumns(g: game) }
        let sections = model.read { $0.scorecard(g: game) }
        let leadColumns = Set(model.read { $0.leadColumns(g: game) }.map { Int($0.intValue) })
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(model.read { $0.status(g: game) }).font(.title3.bold())
                Text("\(game.courseName) · \(game.dateText)")
                    .font(.subheadline).foregroundStyle(.secondary)
                Text(model.read { $0.formatLabel(g: game) })
                    .font(.caption).foregroundStyle(.secondary)
            }
            ForEach(sections.indices, id: \.self) { i in
                section(sections[i], columns: columns, leadColumns: leadColumns)
            }
        }
    }

    private func section(_ s: CardSection, columns: [String], leadColumns: Set<Int>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(s.title).font(.headline)
            Grid(alignment: .center, horizontalSpacing: 6, verticalSpacing: 6) {
                GridRow {
                    Text("Trou").gridColumnAlignment(.leading)
                    Text("Par")
                    ForEach(columns.indices, id: \.self) { c in
                        Text(columns[c]).lineLimit(1).minimumScaleFactor(0.6)
                    }
                }
                .font(.caption.bold())
                .foregroundStyle(.secondary)
                Divider()
                ForEach(s.rows.indices, id: \.self) { r in
                    let row = s.rows[r]
                    GridRow {
                        Text(row.label)
                        Text(row.par).foregroundStyle(.secondary)
                        ForEach(row.cells.indices, id: \.self) { c in
                            if leadColumns.contains(c) {
                                // Avance du camp en tête (« 1 Up », « 3 & 2 ») à droite de ses scores.
                                Text(row.cells[c])
                                    .font(.caption.bold())
                                    .foregroundStyle(.green)
                                    .lineLimit(1)
                                    .fixedSize()
                                    .gridColumnAlignment(.leading)
                            } else {
                                Text(row.cells[c])
                                    .fontWeight(Int(row.winnerColumn) == c ? .bold : .regular)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background {
                                        if Int(row.winnerColumn) == c {
                                            Capsule().fill(Color.green.opacity(0.25))
                                        }
                                    }
                            }
                        }
                    }
                    .font(row.isTotal ? .subheadline.bold() : .body)
                    .monospacedDigit()
                }
            }
        }
    }
}

// MARK: - Mail et Messages

struct MailComposer: UIViewControllerRepresentable {
    let recipients: [String]
    let subject: String
    let body: String
    let image: Data?
    let onFinish: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    func makeUIViewController(context: Context) -> MFMailComposeViewController {
        let vc = MFMailComposeViewController()
        vc.mailComposeDelegate = context.coordinator
        vc.setToRecipients(recipients)
        vc.setSubject(subject)
        vc.setMessageBody(body, isHTML: false)
        if let image { vc.addAttachmentData(image, mimeType: "image/png", fileName: "carte.png") }
        return vc
    }

    func updateUIViewController(_ vc: MFMailComposeViewController, context: Context) {}

    final class Coordinator: NSObject, MFMailComposeViewControllerDelegate {
        let onFinish: () -> Void
        init(onFinish: @escaping () -> Void) { self.onFinish = onFinish }

        func mailComposeController(_ controller: MFMailComposeViewController,
                                   didFinishWith result: MFMailComposeResult, error: Error?) {
            onFinish()
        }
    }
}

struct MessageComposer: UIViewControllerRepresentable {
    let recipients: [String]
    let body: String
    let image: Data?
    let onFinish: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    func makeUIViewController(context: Context) -> MFMessageComposeViewController {
        let vc = MFMessageComposeViewController()
        vc.messageComposeDelegate = context.coordinator
        vc.recipients = recipients
        vc.body = body
        if let image, MFMessageComposeViewController.canSendAttachments() {
            vc.addAttachmentData(image, typeIdentifier: "public.png", filename: "carte.png")
        }
        return vc
    }

    func updateUIViewController(_ vc: MFMessageComposeViewController, context: Context) {}

    final class Coordinator: NSObject, MFMessageComposeViewControllerDelegate {
        let onFinish: () -> Void
        init(onFinish: @escaping () -> Void) { self.onFinish = onFinish }

        func messageComposeViewController(_ controller: MFMessageComposeViewController,
                                          didFinishWith result: MessageComposeResult) {
            onFinish()
        }
    }
}
