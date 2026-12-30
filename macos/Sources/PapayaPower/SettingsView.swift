import SwiftUI
import UniformTypeIdentifiers
import PapayaCore

struct SettingsView: View {
    var body: some View {
        TabView {
            GeneralTab().tabItem { Label(tr("Général"), systemImage: "gearshape") }
            ReadingSettings().tabItem { Label(tr("Relevés"), systemImage: "gauge.medium") }
            MenuBarSettings().tabItem { Label(tr("Barre des menus"), systemImage: "battery.75") }
            NotificationSettings().tabItem { Label(tr("Notifications"), systemImage: "bell") }
            HistorySettings().tabItem { Label(tr("Historique"), systemImage: "clock") }
            UPSSettings().tabItem { Label(tr("Onduleurs"), systemImage: "powerplug") }
            ExportSettings().tabItem { Label(tr("Supervision"), systemImage: "antenna.radiowaves.left.and.right") }
            PrintingSettings().tabItem { Label(tr("Impression"), systemImage: "printer") }
            AboutTab().tabItem { Label(tr("À propos"), systemImage: "info.circle") }
        }
        .frame(width: 800, height: 480)
        .background(WindowBridgeInstaller())
    }
}

struct ReadingSettings: View {
    @EnvironmentObject var model: AppModel
    @AppStorage(Pref.refreshSeconds) private var refresh = 10
    @AppStorage(Pref.iosEnabled) private var ios = true
    @AppStorage(Pref.iosScanSeconds) private var iosScan = 120
    @AppStorage(Pref.shareOnNetwork) private var share = true
    @AppStorage(Pref.role) private var role = "member"
    @AppStorage(Pref.networkKey) private var networkKey = ""
    @AppStorage(Pref.peripheralsEnabled) private var peripherals = true

    var body: some View {
        Form {
            Picker(tr("Actualiser toutes les"), selection: $refresh) {
                ForEach([2, 5, 10, 30, 60], id: \.self) { Text("\($0) s").tag($0) }
            }
            .onChange(of: refresh) { _ in model.schedule() }
            Toggle(tr("Chercher les iPhone et iPad"), isOn: $ios)
                .disabled(!IOSDevices.shared.isAvailable)
            Picker(tr("Chercher les appareils toutes les"), selection: $iosScan) {
                ForEach([60, 120, 300, 900], id: \.self) { Text("\($0 / 60) min").tag($0) }
            }
            .disabled(!ios)
            .onChange(of: iosScan) { _ in model.schedule() }
            Text(tr("L'appareil doit faire confiance à ce Mac (toucher « Se fier » une fois, en USB). En Wi-Fi : cocher « Afficher cet iPhone en Wi-Fi » dans le Finder."))
                .font(.caption).foregroundStyle(.secondary)
            Toggle(tr("Lire les claviers, souris et casques Bluetooth"), isOn: $peripherals)
                .onChange(of: peripherals) { _ in model.readPeripherals() }
            Section(tr("Réseau local")) {
                Picker(tr("Rôle"), selection: $role) {
                    Text(tr("Membre : ne voit que ses relevés")).tag("member")
                    Text(tr("Maître : voit tous les ordinateurs")).tag("master")
                }
                .onChange(of: role) { _ in model.applyNetworkPrefs() }
                Toggle(tr("Partager les relevés de ce Mac avec le maître"), isOn: $share)
                    .onChange(of: share) { _ in model.applyNetworkPrefs() }
                SecureField(tr("Clé réseau (facultative)"), text: $networkKey)
                Text(tr("Le maître trouve les ordinateurs où PapayaPower tourne, garde leurs relevés et les publie vers le Pushgateway. Avec une clé réseau, un membre ne répond qu'à un maître qui a la même. Lecture seule, réseau local seulement."))
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

struct MenuBarSettings: View {
    @EnvironmentObject var model: AppModel
    @AppStorage(Pref.menuBarEnabled) private var menuBar = true
    @AppStorage(Pref.menuBarShowIcon) private var showIcon = true
    @AppStorage(Pref.menuBarStyle) private var style = MenuBarStyle.percent.rawValue
    @AppStorage(Pref.menuBarSource) private var source = "auto"

    var body: some View {
        Form {
            Group {
                Toggle(tr("Icône de batterie"), isOn: $showIcon)
                Picker(tr("Texte"), selection: $style) {
                    ForEach(MenuBarStyle.allCases) { Text($0.label).tag($0.rawValue) }
                }
                Picker(tr("Suivre"), selection: $source) {
                    Text(tr("Automatique")).tag("auto")
                    if model.mac != nil { Text(tr("Ce Mac")).tag("mac") }
                    ForEach(model.ios, id: \.deviceID) { Text($0.deviceName).tag("ios:" + $0.deviceID) }
                    ForEach(model.ups) { Text(tr("Onduleur · \($0.name)")).tag("ups:" + $0.id) }
                }
                LabeledContent(tr("Aperçu")) {
                    MenuBarLabel().environmentObject(model)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(RoundedRectangle(cornerRadius: 5).fill(Color.secondary.opacity(0.12)))
                }
            }
            .disabled(!menuBar)
            Text(tr("Automatique suit la batterie de ce Mac. Sans batterie : un onduleur (d'abord celui qui est sur batterie), puis un iPhone ou un iPad."))
                .font(.caption).foregroundStyle(.secondary)
        }
        .formStyle(.grouped)
    }
}

struct NotificationSettings: View {
    @AppStorage(Pref.notifyEnabled) private var enabled = true
    @AppStorage(Pref.notifyPercent) private var percent = 15
    @AppStorage(Pref.notifyMinutes) private var minutes = 0
    @AppStorage(Pref.notifyIOSPercent) private var iosPercent = 0
    @AppStorage(Pref.notifyUPS) private var ups = true
    @AppStorage(Pref.notifyPeripheralPercent) private var btPercent = 15

    var body: some View {
        Form {
            Toggle(tr("Envoyer des notifications"), isOn: $enabled)
            Group {
                stepper(tr("Batterie du Mac sous \(percent) %"), $percent, 0...95)
                stepper(minutes == 0 ? tr("Temps restant du Mac : désactivé") : tr("Temps restant du Mac sous \(minutes) min"),
                        $minutes, 0...120)
                stepper(iosPercent == 0 ? tr("iPhone et iPad : désactivé") : tr("iPhone et iPad sous \(iosPercent) %"),
                        $iosPercent, 0...95)
                stepper(btPercent == 0 ? tr("Accessoires Bluetooth : désactivé") : tr("Accessoire Bluetooth sous \(btPercent) %"),
                        $btPercent, 0...95)
                Toggle(tr("Onduleur sur batterie ou presque vide"), isOn: $ups)
            }
            .disabled(!enabled)
            Text(tr("Chaque alerte part une fois au passage du seuil, puis se réarme quand le niveau remonte."))
                .font(.caption).foregroundStyle(.secondary)
        }
        .formStyle(.grouped)
    }

    /// Stepper first, text on its right — same column as the checkboxes.
    func stepper(_ title: String, _ value: Binding<Int>, _ range: ClosedRange<Int>) -> some View {
        HStack(spacing: 6) {
            Stepper(title, value: value, in: range, step: 5).labelsHidden()
            Text(title).monospacedDigit()
        }
    }
}

struct HistorySettings: View {
    @EnvironmentObject var model: AppModel
    @AppStorage(Pref.autoSave) private var autoSave = AutoSave.daily.rawValue

    var body: some View {
        Form {
            Picker(tr("Enregistrer les relevés"), selection: $autoSave) {
                ForEach(AutoSave.allCases) { Text($0.label).tag($0.rawValue) }
            }
            if let url = model.history?.url {
                LabeledContent(tr("Base de données")) {
                    Button(url.lastPathComponent) { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                        .buttonStyle(.link)
                }
            }
            Text(tr("Les relevés restent sur ce Mac. ⌘S en enregistre un tout de suite.")).font(.caption).foregroundStyle(.secondary)
        }
        .formStyle(.grouped)
    }
}

struct UPSSettings: View {
    @EnvironmentObject var model: AppModel
    @AppStorage(Pref.nutHosts) private var hosts = ""

    var body: some View {
        Form {
            Text(tr("macOS détecte seul un onduleur branché en USB : rien à régler."))
                .font(.callout)
            TextField(tr("Serveurs NUT"), text: $hosts, prompt: Text("nas.local, 10.0.0.5:3493"))
                .onSubmit { model.refresh() }
            Text(tr("Serveurs Network UPS Tools (upsd) à lire, séparés par des virgules. Lecture seule, sans identifiant."))
                .font(.caption).foregroundStyle(.secondary)
            if let e = model.nutError {
                Text(e).font(.caption).foregroundStyle(.orange)
            }
            Button(tr("Tester")) { model.refresh() }
        }
        .formStyle(.grouped)
    }
}

struct ExportSettings: View {
    @EnvironmentObject var model: AppModel
    @AppStorage(Pref.pushEnabled) private var enabled = false
    @AppStorage(Pref.pushURL) private var url = ""
    @AppStorage(Pref.pushUser) private var user = ""
    @AppStorage(Pref.pushSeconds) private var seconds = 300
    @State private var password = Keychain.get("pushgateway") ?? ""

    var body: some View {
        Form {
            Toggle(tr("Publier vers un Pushgateway Prometheus"), isOn: $enabled)
            Group {
                TextField("URL", text: $url, prompt: Text("https://pushgateway.example.com"))
                if let typed = URL(string: url), typed.scheme != nil, !Pushgateway.isSafe(typed) {
                    Text(tr("Adresse refusée : il faut https, à la maison aussi.")).font(.caption).foregroundStyle(.red)
                }
                TextField(tr("Utilisateur"), text: $user)
                SecureField(tr("Mot de passe"), text: $password)
                    .onSubmit { Keychain.set("pushgateway", password) }
                Picker(tr("Toutes les"), selection: $seconds) {
                    ForEach([60, 300, 900], id: \.self) { Text("\($0 / 60) min").tag($0) }
                }
                .onChange(of: seconds) { _ in model.schedule() }
                HStack {
                    Button(tr("Envoyer")) {
                        Keychain.set("pushgateway", password)
                        model.push()
                    }
                    if let (date, result) = model.lastPush {
                        Text("\(date.formatted(date: .omitted, time: .standard)): \(result)")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .disabled(!enabled)
            Text(tr("Mesures papaya_battery_* et papaya_ups_*, job « papayapower », instance = nom de ce Mac. Le mot de passe est dans le Trousseau."))
                .font(.caption).foregroundStyle(.secondary)
        }
        .formStyle(.grouped)
        .onDisappear { Keychain.set("pushgateway", password) }
    }
}

struct PrintingSettings: View {
    @AppStorage(Pref.macTemplate) private var macTemplate = ""
    @AppStorage(Pref.iosTemplate) private var iosTemplate = ""

    var body: some View {
        Form {
            templateRow(tr("Modèle de rapport du Mac"), $macTemplate)
            templateRow(tr("Modèle de rapport iPhone et iPad"), $iosTemplate)
            Text(tr("Un fichier HTML avec des repères comme $MAC_BATTERY_HEALTH_PERCENT, $MAC_BATTERY_CYCLECOUNT, $IOS_BATTERY_MAH, $REPORT_CREATION. Vide : le modèle intégré."))
                .font(.caption).foregroundStyle(.secondary)
            Button(tr("Enregistrer les modèles intégrés…")) { ReportPrinter.saveDefaultTemplates() }
        }
        .formStyle(.grouped)
    }

    func templateRow(_ title: String, _ binding: Binding<String>) -> some View {
        LabeledContent(title) {
            HStack {
                Text(binding.wrappedValue.isEmpty ? tr("Intégré") : (binding.wrappedValue as NSString).lastPathComponent)
                    .foregroundStyle(.secondary)
                Button(tr("Choisir…")) {
                    let p = NSOpenPanel()
                    p.allowedContentTypes = [.html]
                    if p.runModal() == .OK, let u = p.url { binding.wrappedValue = u.path }
                }
                if !binding.wrappedValue.isEmpty {
                    Button(tr("Réinitialiser")) { binding.wrappedValue = "" }
                }
            }
        }
    }
}
