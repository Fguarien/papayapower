import AppKit
import ServiceManagement
import SwiftUI

// What every Mac app of ours shares: General and About tabs, theme, language, icon placement,
// help window, log. Same file in every app; what differs lives in SocleApp.swift.
// Rules: homelab-vault, 20-runbooks/socle-appli-maison.md, § 8, 9 and 12.

/// Translated text. The French text is the key.
func tr(_ key: String.LocalizationValue) -> String { String(localized: key, bundle: AppLanguage.bundle) }
/// Same, for a text kept in a table (help topics): the caller must have it in the strings files.
func fixed(_ key: String) -> String { AppLanguage.bundle.localizedString(forKey: key, value: nil, table: nil) }

enum Appearance: String, CaseIterable, Identifiable {
    case system, light, dark
    static let key = "appearance"
    var id: String { rawValue }
    var title: String {
        switch self {
        case .system: return tr("Système")
        case .light: return tr("Clair")
        case .dark: return tr("Sombre")
        }
    }

    @MainActor static func apply() {
        switch Appearance(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .system {
        case .system: NSApp.appearance = nil
        case .light: NSApp.appearance = NSAppearance(named: .aqua)
        case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }
}

enum AppLanguage {
    /// Each language is written in itself, to be found from a language one cannot read.
    static let all = [("fr", "Français"), ("en", "English"), ("nl", "Nederlands"), ("de", "Deutsch"), ("es", "Español")]
    /// Where the texts are read. The tests point it at one language to draw the views in it.
    nonisolated(unsafe) static var bundle = Bundle.main

    /// The app's own choice; empty: the system language.
    static var chosen: String {
        get {
            let own = UserDefaults.standard.persistentDomain(forName: Bundle.main.bundleIdentifier ?? "")?["AppleLanguages"] as? [String]
            return own?.first.map { String($0.prefix(2)) } ?? ""
        }
        set {
            if newValue.isEmpty { UserDefaults.standard.removeObject(forKey: "AppleLanguages") }
            else { UserDefaults.standard.set([newValue], forKey: "AppleLanguages") }
        }
    }

    @MainActor static func relaunch() {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = ["-c", "sleep 1; /usr/bin/open \"$0\"", Bundle.main.bundlePath]
        try? p.run()
        NSApp.terminate(nil)
    }
}

/// Log to attach to a report: events, codes and numbers. No app name, path, address or secret. Bounded.
enum Journal {
    static let limit = 256 * 1024
    static var url: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent(SocleApp.name)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("journal.log")
    }
    private static let lock = NSLock()

    static func add(_ event: String, to file: URL = url, limit: Int = limit) {
        lock.lock(); defer { lock.unlock() }
        var data = (try? Data(contentsOf: file)) ?? Data()
        data.append(Data("\(ISO8601DateFormatter().string(from: Date())) \(event)\n".utf8))
        if data.count > limit {
            data = Data(data.suffix(limit / 2))
            if let cut = data.firstIndex(of: 10) { data = Data(data[data.index(after: cut)...]) }
        }
        try? data.write(to: file, options: .atomic)
    }
}

/// First tab, same order everywhere: login, theme, language, icon.
struct GeneralTab: View {
    @AppStorage(Appearance.key) private var appearance = Appearance.system.rawValue
    @AppStorage(SocleApp.menuBarKey) private var menuBar = true
    @AppStorage(SocleApp.dockKey) private var dock = false
    @State private var login = SMAppService.mainApp.status == .enabled
    @State private var loginProblem: String?
    @State private var language = AppLanguage.chosen
    @State private var initialLanguage = AppLanguage.chosen

    var body: some View {
        Form {
            Toggle(tr("Lancer \(SocleApp.name) à l'ouverture de session"), isOn: Binding(get: { login }, set: { on in
                loginProblem = nil
                do { if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } }
                catch { Journal.add("login item: error \((error as NSError).code)"); loginProblem = error.localizedDescription }
                login = SMAppService.mainApp.status == .enabled
                if on, SMAppService.mainApp.status == .requiresApproval { loginProblem = tr("À autoriser dans Réglages Système, Général, Ouverture.") }
            }))
            if let loginProblem { Text(loginProblem).font(.caption).foregroundStyle(.secondary) }
            Picker(tr("Thème"), selection: Binding(get: { appearance }, set: { appearance = $0; Appearance.apply() })) {
                ForEach(Appearance.allCases) { Text($0.title).tag($0.rawValue) }
            }
            Section(tr("Langue")) {
                Picker(tr("Langue"), selection: Binding(get: { language }, set: { language = $0; AppLanguage.chosen = $0 })) {
                    Text(tr("Langue du système")).tag("")
                    ForEach(AppLanguage.all, id: \.0) { Text(verbatim: $0.1).tag($0.0) }
                }
                if language != initialLanguage {
                    HStack {
                        Text(tr("La langue change au prochain lancement.")).foregroundStyle(.secondary)
                        Spacer()
                        Button(tr("Relancer \(SocleApp.name)")) { AppLanguage.relaunch() }
                    }
                }
            }
            Section(tr("Icône de \(SocleApp.name)")) {
                Toggle(tr("Dans la barre des menus"), isOn: Binding(get: { menuBar }, set: { on in
                    if !on && !dock { dock = true }
                    menuBar = on
                    Presence.apply()
                }))
                Toggle(tr("Dans le Dock"), isOn: Binding(get: { dock }, set: { on in
                    if !on && !menuBar { menuBar = true }
                    dock = on
                    Presence.apply()
                }))
                Text(tr("Au moins une des deux reste active.")).font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

/// Last tab: icon, name, version and build, contact, code, log.
struct AboutTab: View {
    static let contact = "contact@savethemall.eu"
    static var version: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "" }
    static var build: String { Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "" }
    @State private var problem: String?

    static func mail(version: String) -> URL? {
        var link = URLComponents()
        link.scheme = "mailto"; link.path = contact
        link.queryItems = [URLQueryItem(name: "subject", value: "\(SocleApp.name) \(version)")]
        return link.url
    }

    var body: some View {
        VStack(spacing: 12) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 88, height: 88)
            Text(verbatim: SocleApp.name).font(.title.bold())
            Text(tr("Version \(Self.version) (\(Self.build))")).foregroundStyle(.secondary).textSelection(.enabled)
            Text(SocleApp.tagline).multilineTextAlignment(.center)
            if let mail = Self.mail(version: Self.version) {
                Link(destination: mail) { Label(tr("Écrire à \(Self.contact)"), systemImage: "envelope") }
            }
            Link(destination: SocleApp.repository) { Label(tr("Voir le code sur GitHub"), systemImage: "chevron.left.forwardslash.chevron.right") }
            HStack {
                Button(tr("Exporter le journal…")) { export() }
                Button(tr("Aide \(SocleApp.name)")) { HelpWindow.shared.show() }
            }
            Text(tr("Le journal contient des événements, des codes d'erreur et des nombres : ni nom d'app, ni adresse, ni jeton."))
                .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
            if let problem { Text(problem).font(.caption).foregroundStyle(.red) }
        }
        .padding(24).frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func export() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "\(SocleApp.name)-journal.txt"
        guard panel.runModal() == .OK, let to = panel.url else { return }
        do { try ((try? Data(contentsOf: Journal.url)) ?? Data()).write(to: to, options: .atomic); problem = nil }
        catch { problem = error.localizedDescription }
    }
}

struct HelpTopic: Identifiable {
    let title: String
    let symbol: String
    let entries: [(name: String, text: String)]
    var id: String { title }
}

struct SocleHelpView: View {
    @State private var selection: String? = SocleApp.help[0].id
    @State private var search = ""

    private var topics: [HelpTopic] {
        guard !search.isEmpty else { return SocleApp.help.filter { $0.id == selection } }
        return SocleApp.help.compactMap { topic in
            let found = topic.entries.filter { [topic.title, $0.name, $0.text].contains { fixed($0).localizedStandardContains(search) } }
            return found.isEmpty ? nil : HelpTopic(title: topic.title, symbol: topic.symbol, entries: found)
        }
    }

    var body: some View {
        NavigationSplitView {
            List(SocleApp.help, selection: Binding(get: { selection }, set: { selection = $0; search = "" })) { topic in
                Label { Text(fixed(topic.title)) } icon: { Image(systemName: topic.symbol) }.tag(topic.id)
            }
            .navigationSplitViewColumnWidth(min: 220, ideal: 260)
        } detail: {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    if topics.isEmpty { Text(tr("Rien trouvé pour « \(search) ».")).foregroundStyle(.secondary) }
                    ForEach(topics) { topic in
                        Text(fixed(topic.title)).font(.title2.bold())
                        ForEach(topic.entries, id: \.name) { entry in
                            VStack(alignment: .leading, spacing: 3) {
                                Text(fixed(entry.name)).font(.headline)
                                Text(fixed(entry.text)).foregroundStyle(.secondary).textSelection(.enabled)
                            }
                        }
                    }
                }
                .frame(maxWidth: 620, alignment: .leading).frame(maxWidth: .infinity, alignment: .leading).padding(24)
            }
        }
        .searchable(text: $search, prompt: Text(tr("Chercher dans l'aide")))
    }
}

/// Plain AppKit window: reachable from a menu bar panel, where SwiftUI scenes open nothing visible.
@MainActor final class HelpWindow {
    static let shared = HelpWindow()
    private var window: NSWindow?

    func show() {
        let w = window ?? make()
        window = w
        NSApp.activate(ignoringOtherApps: true)
        w.makeKeyAndOrderFront(nil)
    }

    private func make() -> NSWindow {
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 860, height: 560),
                         styleMask: [.titled, .closable, .resizable, .miniaturizable, .fullSizeContentView],
                         backing: .buffered, defer: false)
        w.contentViewController = NSHostingController(rootView: SocleHelpView())
        w.title = tr("Aide \(SocleApp.name)")
        w.setContentSize(NSSize(width: 860, height: 560))
        w.isReleasedWhenClosed = false
        w.center()
        return w
    }
}
