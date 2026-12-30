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

    init(url: URL) { self.url = url }

    init?(_ text: String) {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard value.range(of: #"^https://[a-z0-9][a-z0-9-]{0,62}\.gradio\.live/?$"#,
                          options: .regularExpression) != nil,
              let url = URL(string: value) else { return nil }
        self.url = url
    }
}

struct ConnectionView: View {
    @AppStorage("lastSession") private var address = ""
    @State private var draft = ""
    @State private var session: Session?
    @State private var status = "Χωρίς σύνδεση"
    @State private var online = false
    @State private var checkID = UUID()
    @Environment(\.scenePhase) private var phase
    private let colab = URL(string: "https://colab.research.google.com/github/konior14/ai-image-app/blob/main/Studio.ipynb")!

    var body: some View {
        NavigationView {
            Form {
                Section {
                    Label(status, systemImage: online ? "checkmark.circle.fill" : "antenna.radiowaves.left.and.right")
                        .foregroundColor(online ? .green : .secondary)
                    if let link = Session(address) {
                        Text(link.url.host ?? "").font(.footnote)
                        Button("Άνοιγμα στούντιο") { session = link }
                        Button("Έλεγχος σύνδεσης") { verify(false) }
                    }
                }
                Section("Νέα συνεδρία") {
                    Button { session = Session(url: colab) } label: {
                        Label("Άνοιγμα Colab", systemImage: "bolt.fill")
                    }
                    Text("Επίλεξε GPU και Εκτέλεση όλων. Πάτησε το κουμπί επιστροφής που εμφανίζεται στο notebook. Η GPU καταναλώνει μονάδες μέχρι να τερματιστεί.")
                    Link("Άνοιγμα στο Safari", destination: colab)
                }
                Section("Χειροκίνητη σύνδεση") {
                    TextField("https://….gradio.live", text: $draft)
                        .keyboardType(.URL).textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                    Button("Σύνδεση") { connect(draft) }.disabled(Session(draft) == nil)
                    Button("Ανάκτηση από GitHub") {
                        Task { await refresh() }
                    }
                    if !address.isEmpty {
                        Button("Διαγραφή συνδέσμου", role: .destructive) {
                            address = ""
                            draft = ""
                            verify(false)
                        }
                    }
                }
                Section {
                    Text("Έλεγξε το όνομα του server πριν συνδεθείς ως studio. Για αποθήκευση κράτησε πατημένη την εικόνα και επίλεξε Αποθήκευση στις Φωτογραφίες.")
                }
            }.navigationTitle("AI Image Studio")
        }.navigationViewStyle(.stack)
        .sheet(item: $session) { Browser(url: $0.url) }
        .onAppear { verify(true) }
        .onChange(of: phase) { value in
            if value == .active && session == nil { verify(false) }
        }
        .onOpenURL { url in
            guard url.scheme == "aiimagestudio", url.host == "connect",
                  let host = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                    .queryItems?.first(where: { $0.name == "host" })?.value,
                  Session("https://" + host) != nil else { return }
            session = nil
            connect("https://" + host)
        }
    }

    private func connect(_ value: String) {
        guard let link = Session(value) else { return }
        address = link.url.absoluteString
        verify(true)
    }

    private func verify(_ open: Bool) {
        let id = UUID()
        checkID = id
        online = false
        guard let link = Session(address) else { status = "Χωρίς σύνδεση"; return }
        status = "Έλεγχος συνεδρίας…"
        Task { @MainActor in
            do {
                let request = URLRequest(url: link.url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
                let (data, response) = try await URLSession.shared.data(for: request)
                guard (response as? HTTPURLResponse)?.statusCode == 200,
                      response.url?.host == link.url.host,
                      String(decoding: data, as: UTF8.self).contains("AIStudioV2")
                else { throw URLError(.badServerResponse) }
                guard checkID == id else { return }
                online = true
                status = "Στούντιο online"
                if open && session == nil { session = link }
            } catch {
                if checkID == id { status = "Δεν επιβεβαιώθηκε σύνδεση" }
            }
        }
    }

    @MainActor private func refresh() async {
        let url = URL(string: "https://raw.githubusercontent.com/konior14/ai-image-app/main/url.txt")!
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200,
                  let link = Session(String(decoding: data, as: UTF8.self)) else { throw URLError(.badServerResponse) }
            draft = link.url.absoluteString
        } catch { status = "Αποτυχία ανάκτησης" }
    }
}

struct Browser: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> SFSafariViewController {
        SFSafariViewController(url: url)
    }
    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}
