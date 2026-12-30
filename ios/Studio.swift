import SwiftUI
import WebKit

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
            if let active = session {
                Browser(url: active.url)
                    .id(active.id)
                    .navigationTitle(active.url.host ?? "Studio")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .navigationBarLeading) {
                            Button("Πίσω") { session = nil }
                        }
                        ToolbarItem(placement: .navigationBarTrailing) {
                            Link(destination: active.url) {
                                Image(systemName: "safari").accessibilityLabel("Άνοιγμα στον browser")
                            }
                        }
                    }
            } else {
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
                        Link(destination: colab) {
                            Label("Άνοιγμα Colab στον browser", systemImage: "bolt.fill")
                        }
                        Text("Επίλεξε GPU και Εκτέλεση όλων. Πάτησε το κουμπί επιστροφής που εμφανίζεται στο notebook. Η GPU καταναλώνει μονάδες μέχρι να τερματιστεί.")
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
            }
        }.navigationViewStyle(.stack)
        .onAppear { verify(true) }
        .onChange(of: phase) { value in
            if value == .active && session == nil && !online { verify(true) }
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

struct Browser: UIViewRepresentable {
    let url: URL

    func makeCoordinator() -> Coordinator { Coordinator(url: url) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        let web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = context.coordinator
        web.load(URLRequest(url: url))
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate {
        let url: URL
        init(url: URL) { self.url = url }

        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard action.targetFrame?.isMainFrame != false else {
                decisionHandler(.allow)
                return
            }
            let target = action.request.url
            let trusted = target?.scheme == "https" && target?.host == url.host && target?.port == url.port
            decisionHandler(trusted ? .allow : .cancel)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
                     withError error: Error) {
            guard (error as NSError).code != NSURLErrorCancelled else { return }
            webView.loadHTMLString("""
                <meta name="viewport" content="width=device-width">
                <p style="font:18px system-ui;padding:20px">Αποτυχία σύνδεσης. Πάτησε Πίσω και έλεγξε τη συνεδρία.</p>
                """, baseURL: url)
        }
    }
}
