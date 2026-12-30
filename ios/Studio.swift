import SwiftUI
import SafariServices

@main
struct Studio: App {
    var body: some Scene {
        WindowGroup { ConnectionView() }
    }
}

struct Session: Identifiable {
    let id = UUID()
    let url: URL

    init?(_ text: String) {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard value.range(of: #"^https://[a-z0-9][a-z0-9-]{0,62}\.gradio\.live/?$"#,
                          options: .regularExpression) != nil,
              let url = URL(string: value) else { return nil }
        self.url = url
    }
}

struct ConnectionView: View {
    @State private var address = ""
    @State private var session: Session?
    @State private var loading = false
    @State private var message = ""

    var body: some View {
        NavigationView {
            Form {
                Section("Google Colab") {
                    Text("Εκτέλεσε το notebook και έλεγξε ότι ο σύνδεσμος ανήκει στη δική σου συνεδρία.")
                    TextField("https://….gradio.live", text: $address)
                        .keyboardType(.URL).textInputAutocapitalization(.never)
                        .disableAutocorrection(true).accessibilityLabel("Σύνδεσμος Gradio")
                    Button("Άνοιγμα στούντιο") { session = Session(address) }
                        .disabled(Session(address) == nil)
                    if !address.isEmpty && Session(address) == nil {
                        Text("Χρειάζεται σύνδεσμος HTTPS του gradio.live.")
                    }
                }
                Section {
                    Button("Ανάκτηση από GitHub") {
                        Task { await refresh() }
                    }.disabled(loading)
                    if loading { ProgressView() }
                    if !message.isEmpty { Text(message) }
                }
            }.navigationTitle("AI Image")
        }.navigationViewStyle(.stack)
        .sheet(item: $session) { Browser(url: $0.url) }
    }

    @MainActor private func refresh() async {
        let previous = address
        loading = true
        message = ""
        defer { loading = false }
        do {
            let url = URL(string: "https://raw.githubusercontent.com/konior14/ai-image-app/main/url.txt")!
            let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200,
                  let link = Session(String(decoding: data, as: UTF8.self)) else {
                throw URLError(.badServerResponse)
            }
            if address == previous {
                address = link.url.absoluteString
                message = "Ο σύνδεσμος μπορεί να έχει λήξει. Έλεγξέ τον στο Colab."
            }
        } catch {
            message = "Αποτυχία ανάκτησης. Επικόλλησε τον σύνδεσμο από το Colab."
        }
    }
}

struct Browser: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> SFSafariViewController {
        SFSafariViewController(url: url)
    }
    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}
