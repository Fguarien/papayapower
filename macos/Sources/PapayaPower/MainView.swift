import SwiftUI
import PapayaCore

enum SidebarItem: Hashable {
    case mac
    case ios(String)
    case ups(String)
    case peerBattery(String, String)   // peer name, device id
    case peerUPS(String, String)       // peer name, ups id
    case peripheral(String, String)    // peer name ("" = this Mac), Bluetooth address
    case history
}

struct MainView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        NavigationSplitView {
            List(selection: $model.detailsSelection) {
                Section(tr("Ce Mac")) {
                    Label(MachineInfo.current.displayName, systemImage: "laptopcomputer")
                        .tag(SidebarItem.mac)
                }
                Section {
                    ForEach(model.ios, id: \.deviceID) { d in
                        Label(d.deviceName, systemImage: d.model?.hasPrefix("iPad") == true ? "ipad" : "iphone")
                            .badge(d.chargePercent.map { "\(Int($0)) %" } ?? "")
                            .tag(SidebarItem.ios(d.deviceID))
                    }
                    if model.ios.isEmpty {
                        Text(IOSDevices.shared.isAvailable ? tr("Branchez un appareil en USB ou activez la synchro Wi-Fi.")
                                                           : tr("iOS n'est pas pris en charge sur ce Mac."))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                } header: {
                    HStack {
                        Text(tr("iPhone et iPad"))
                        Spacer()
                        if model.iosScanning { ProgressView().controlSize(.mini) }
                    }
                }
                // Only once a UPS shows up (or a configured NUT server fails, so the error is seen).
                if !model.ups.isEmpty || model.nutError != nil {
                    Section(tr("Onduleurs")) {
                        ForEach(model.ups) { u in
                            Label(u.name, systemImage: u.onBattery == true ? "bolt.slash" : "powerplug")
                                .badge(u.chargePercent.map { "\(Int($0)) %" } ?? "")
                                .tag(SidebarItem.ups(u.id))
                        }
                        if let e = model.nutError {
                            Text(e).font(.caption).foregroundStyle(.orange)
                        }
                    }
                }
                if !model.peripherals.isEmpty {
                    Section("Bluetooth") {
                        ForEach(model.peripherals) { d in
                            PeripheralRow(p: d, via: nil).tag(SidebarItem.peripheral("", d.id))
                        }
                    }
                }
                if model.isMaster && !model.peers.isEmpty {
                    Section(tr("Réseau")) {
                        ForEach(model.peers) { p in
                            if let r = p.readings {
                                ForEach(r.batteries, id: \.deviceID) { b in
                                    Label {
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(b.kind == .mac ? p.name : b.deviceName)
                                            Text(b.kind == .mac ? b.deviceName : tr("par \(p.name)"))
                                                .font(.caption2).foregroundStyle(.secondary)
                                        }
                                    } icon: {
                                        Image(systemName: b.kind == .ios ? "iphone" : "laptopcomputer")
                                    }
                                    .badge(b.chargePercent.map { "\(Int($0)) %" } ?? "")
                                    .tag(SidebarItem.peerBattery(p.name, b.deviceID))
                                }
                                ForEach(r.ups) { u in
                                    Label("\(u.name) · \(p.name)", systemImage: u.onBattery == true ? "bolt.slash" : "powerplug")
                                        .badge(u.chargePercent.map { "\(Int($0)) %" } ?? "")
                                        .tag(SidebarItem.peerUPS(p.name, u.id))
                                }
                                ForEach(r.peripherals ?? []) { d in
                                    PeripheralRow(p: d, via: p.name).tag(SidebarItem.peripheral(p.name, d.id))
                                }
                                if r.batteries.isEmpty && r.ups.isEmpty && (r.peripherals ?? []).isEmpty {
                                    Label(tr("\(p.name) : pas de batterie"), systemImage: "desktopcomputer")
                                        .foregroundStyle(.secondary)
                                }
                            } else {
                                Label("\(p.name) — \(p.error ?? tr("connexion…"))", systemImage: "wifi.exclamationmark")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                Section(tr("Historique")) {
                    Label(tr("Relevés enregistrés"), systemImage: "chart.xyaxis.line")
                        .tag(SidebarItem.history)
                }
            }
            .navigationSplitViewColumnWidth(min: 200, ideal: 230)
        } detail: {
            switch model.detailsSelection {
            case .history:
                HistoryView()
            case .mac, .none:
                if let m = model.mac {
                    BatteryDetailView(snapshot: m)
                } else {
                    NoBatteryView()
                }
            case .ios(let id):
                if let d = model.ios.first(where: { $0.deviceID == id }) {
                    BatteryDetailView(snapshot: d)
                } else {
                    ContentUnavailable(title: tr("Appareil absent"), symbol: "iphone.slash")
                }
            case .ups(let id):
                if let u = model.ups.first(where: { $0.id == id }) {
                    UPSDetailView(ups: u)
                } else {
                    ContentUnavailable(title: tr("Onduleur absent"), symbol: "powerplug")
                }
            case .peerBattery(let peer, let id):
                if let r = model.peers.first(where: { $0.name == peer })?.readings,
                   let b = r.batteries.first(where: { $0.deviceID == id }) {
                    BatteryDetailView(snapshot: b)
                } else {
                    ContentUnavailable(title: tr("Injoignable"), symbol: "wifi.exclamationmark")
                }
            case .peripheral(let peer, let id):
                let list = peer.isEmpty ? model.peripherals
                    : model.peers.first(where: { $0.name == peer })?.readings?.peripherals ?? []
                if let d = list.first(where: { $0.id == id }) {
                    PeripheralDetailView(p: d)
                } else {
                    ContentUnavailable(title: tr("Accessoire absent"), symbol: "dot.radiowaves.left.and.right")
                }
            case .peerUPS(let peer, let id):
                if let r = model.peers.first(where: { $0.name == peer })?.readings,
                   let u = r.ups.first(where: { $0.id == id }) {
                    UPSDetailView(ups: u)
                } else {
                    ContentUnavailable(title: tr("Injoignable"), symbol: "wifi.exclamationmark")
                }
            }
        }
        .toolbar {
            ToolbarItemGroup {
                Button { model.refresh(); model.scanIOS(); model.fetchPeers() } label: { Image(systemName: "arrow.clockwise") }
                    .help(tr("Actualiser"))
                HelpButton()
            }
        }
    }
}

struct ContentUnavailable: View {
    var title: String
    var symbol: String
    var message: String = ""
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: symbol).font(.system(size: 44)).foregroundStyle(.secondary)
            Text(title).font(.title3.bold())
            if !message.isEmpty {
                Text(message).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 380)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct NoBatteryView: View {
    @EnvironmentObject var model: AppModel
    var body: some View {
        ContentUnavailable(
            title: tr("Ce Mac n'a pas de batterie"),
            symbol: "powerplug",
            message: model.ups.isEmpty
                ? tr("PapayaPower suit quand même les iPhone, iPad et onduleurs. Branchez un onduleur en USB ou ajoutez un serveur NUT dans les Réglages.")
                : tr("Choisissez un onduleur ou un appareil dans la barre latérale."))
    }
}

// MARK: - Battery detail

struct BatteryDetailView: View {
    @EnvironmentObject var model: AppModel
    var snapshot: BatterySnapshot
    @State private var tab = 0

    var body: some View {
        VStack(spacing: 0) {
            Picker("", selection: $tab) {
                Text(tr("Vue d'ensemble")).tag(0)
                Text(tr("Depuis l'origine")).tag(1)
                Text(tr("Avancé")).tag(2)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(maxWidth: 360)
            .padding(.vertical, 10)

            switch tab {
            case 0: OverviewView(s: snapshot, charge: snapshot.kind == .mac && snapshot.deviceID == model.mac?.deviceID ? model.charge : nil)
            case 1: LifetimeView(s: snapshot)
            default: AdvancedView(raw: snapshot.raw)
            }
        }
        .navigationTitle(snapshot.deviceName)
        .navigationSubtitle([snapshot.model, snapshot.osVersion].compactMap { $0 }.joined(separator: " · "))
        .toolbar {
            ToolbarItemGroup {
                Button { model.saveNow(snapshot) } label: { Image(systemName: "square.and.arrow.down") }
                    .help(tr("Enregistrer ce relevé dans l'historique"))
                Button { ReportPrinter.print(snapshot) } label: { Image(systemName: "printer") }
                    .help(tr("Imprimer un rapport"))
                Button { ReportPrinter.export(snapshot) } label: { Image(systemName: "doc.richtext") }
                    .help(tr("Exporter le rapport en HTML"))
            }
        }
    }
}

struct OverviewView: View {
    var s: BatterySnapshot
    var charge: ChargeStatus? = nil

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                if let charge { ChargeBanner(status: charge).frame(maxWidth: 420) }
                HStack(spacing: 40) {
                    Gauge(title: tr("Charge actuelle"), value: s.chargePercent.map { $0 / 100 },
                          caption: chargeCaption, tint: chargeTint)
                    Gauge(title: tr("Santé de la batterie"), value: s.health,
                          caption: capacityCaption, tint: healthTint)
                }
                .padding(.top, 8)

                Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 9) {
                    row(tr("Cycles de charge"), s.cycleCount.map { c in s.designCycleCount.map { tr("\(c) sur \($0)") } ?? "\(c)" })
                    row(tr("Température"), s.temperature.map(Format.temperature))
                    row(charge == nil ? tr("Puissance de la batterie") : tr("Dernier relevé"), charge != nil ? s.batteryWatts.map { ChargeBanner.flow($0) ?? tr("Aucun courant") } : s.batteryWatts.map { w in
                        Format.watts(w) + (w > 0.05 ? " (\(tr("en charge")))" : w < -0.05 ? " (\(tr("en décharge")))" : "")
                    })
                    row(tr("Tension"), s.voltage.map { String(format: "%.2f V", Double($0) / 1000) })
                    row(tr("Adaptateur secteur"), s.adapterWatts.map { "\($0) W" + (s.adapterName.map { " · \($0)" } ?? "") })
                    if let charge {
                        // The banner already gives the state; the instant one could contradict it.
                        if let t = charge.remaining(s) { row(t.toFull ? tr("Pleine charge dans") : tr("Temps restant"), t.minutes.map(Format.minutes)) }
                    } else {
                        row(s.isCharging == true ? tr("Pleine charge dans") : tr("Temps restant"),
                            (s.isCharging == true ? s.timeToFull : s.timeToEmpty).map(Format.minutes))
                        row(tr("État"), status)
                    }
                    Divider().gridCellColumns(2)
                    row(tr("Fabricant de la batterie"), s.batteryManufacturer)
                    row(tr("Modèle de la batterie"), s.batteryModel)
                    row(tr("Numéro de série de la batterie"), s.batterySerial)
                    row(tr("Fabriquée le"), manufactured)
                    row(tr("Numéro de série de l'appareil"), s.deviceSerial)
                    if let cells = s.cellVoltages, !cells.isEmpty {
                        row(tr("Tension des cellules"), cells.map { String(format: "%.3f", Double($0) / 1000) }.joined(separator: " · ") + " V")
                    }
                    if s.permanentFailure == true {
                        row(tr("Panne définitive"), tr("Oui, signalée par la jauge de la batterie"))
                    }
                }
                .frame(maxWidth: 560, alignment: .leading)
                Text(tr("Relevé à \(s.timestamp.formatted(date: .omitted, time: .standard))"))
                    .font(.caption).foregroundStyle(.tertiary)
            }
            .padding(24)
            .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder
    func row(_ k: String, _ v: String?) -> some View {
        if let v {
            GridRow {
                Text(k).foregroundStyle(.secondary)
                Text(v).textSelection(.enabled)
            }
        }
    }

    var chargeCaption: String {
        if let c = s.currentCapacity, let f = s.fullChargeCapacity, s.kind == .mac || f > 100 {
            return tr("\(c) sur \(f) mAh")
        }
        return s.isCharging == true ? tr("En charge") : ""
    }

    var capacityCaption: String {
        guard let f = s.fullChargeCapacity, let d = s.designCapacity else { return tr("Non communiqué") }
        return tr("\(f) sur \(d) mAh d'origine")
    }

    var status: String? {
        var parts: [String] = []
        if s.externalConnected == true { parts.append(tr("sur secteur")) } else if s.externalConnected == false { parts.append(tr("sur batterie")) }
        if s.isCharging == true { parts.append(tr("en charge")) }
        if s.fullyCharged == true { parts.append(tr("chargée")) }
        return parts.isEmpty ? nil : parts.joined(separator: ", ").capitalizedFirst
    }

    var manufactured: String? {
        guard let d = s.batteryManufactureDate else { return nil }
        var t = d.formatted(date: .abbreviated, time: .omitted)
        if let age = s.batteryAge, let y = age.year, let m = age.month {
            t += " (" + (y > 0 ? tr("\(y) a") + " " : "") + tr("\(m) mois") + ")"
        }
        return t
    }

    var chargeTint: Color {
        guard let c = s.chargePercent else { return .gray }
        return c < 15 ? .red : c < 30 ? .orange : .green
    }

    var healthTint: Color {
        Fmt.healthTint(s.health)
    }
}

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}

/// A large ring gauge with a percentage in the middle.
struct Gauge: View {
    var title: String
    var value: Double?        // 0…1, may exceed 1
    var caption: String
    var tint: Color

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle().stroke(Color.secondary.opacity(0.15), lineWidth: 14)
                Circle()
                    .trim(from: 0, to: min(1, value ?? 0))
                    .stroke(tint, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.easeInOut(duration: 0.6), value: value)
                Text(value.map { String(format: "%.1f %%", $0 * 100) } ?? "—")
                    .font(.system(size: 26, weight: .semibold, design: .rounded))
                    .monospacedDigit()
            }
            .frame(width: 150, height: 150)
            Text(title).font(.headline)
            Text(caption).font(.caption).foregroundStyle(.secondary)
        }
    }
}

// MARK: - Lifetime

struct LifetimeView: View {
    var s: BatterySnapshot

    var body: some View {
        if let l = s.lifetime {
            ScrollView {
                Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 10) {
                    GridRow {
                        Text("").gridColumnAlignment(.leading)
                        Text(tr("Minimum")).font(.caption).foregroundStyle(.secondary)
                        Text(tr("Moyenne")).font(.caption).foregroundStyle(.secondary)
                        Text(tr("Maximum")).font(.caption).foregroundStyle(.secondary)
                    }
                    GridRow {
                        Text(tr("Température")).foregroundStyle(.secondary)
                        Text(l.minimumTemperature.map(Format.temperature) ?? "—")
                        Text(l.averageTemperature.map(Format.temperature) ?? "—")
                        Text(l.maximumTemperature.map(Format.temperature) ?? "—")
                    }
                    GridRow {
                        Text(tr("Tension de la batterie")).foregroundStyle(.secondary)
                        Text(l.minimumPackVoltage.map(volts) ?? "—")
                        Text("")
                        Text(l.maximumPackVoltage.map(volts) ?? "—")
                    }
                    GridRow {
                        Text(tr("Courant de charge")).foregroundStyle(.secondary)
                        Text(""); Text("")
                        Text(l.maximumChargeCurrent.map { "\($0) mA" } ?? "—")
                    }
                    GridRow {
                        Text(tr("Courant de décharge")).foregroundStyle(.secondary)
                        Text(""); Text("")
                        Text(l.maximumDischargeCurrent.map { "\($0) mA" } ?? "—")
                    }
                    Divider().gridCellColumns(4)
                    GridRow {
                        Text(tr("Temps de fonctionnement")).foregroundStyle(.secondary)
                        Text(l.totalOperatingTime.map(hours) ?? "—").gridCellColumns(3)
                    }
                }
                .padding(28)
                .frame(maxWidth: 620, alignment: .leading)
                Text(tr("Valeurs notées par la jauge de la batterie depuis sa fabrication."))
                    .font(.caption).foregroundStyle(.tertiary)
            }
        } else {
            ContentUnavailable(title: tr("Pas de données depuis l'origine"), symbol: "clock.badge.questionmark",
                               message: tr("La jauge de cette batterie ne donne pas ces statistiques."))
        }
    }

    func volts(_ mv: Int) -> String { String(format: "%.2f V", Double(mv) / 1000) }

    func hours(_ h: Int) -> String {
        let days = Double(h) / 24
        return tr("\(h) h (\(Int(days.rounded())) jours)")
    }
}

// MARK: - Advanced

struct AdvancedView: View {
    var raw: [String: String]
    @State private var filter = ""

    struct Row: Identifiable { var id: String { key }; var key: String; var value: String }

    var rows: [Row] {
        raw.filter { filter.isEmpty || $0.key.localizedCaseInsensitiveContains(filter) || $0.value.localizedCaseInsensitiveContains(filter) }
            .sorted { $0.key < $1.key }
            .map { Row(key: $0.key, value: $0.value) }
    }

    var body: some View {
        VStack(spacing: 0) {
            Table(rows) {
                TableColumn(tr("Clé"), value: \.key).width(min: 180, ideal: 280)
                TableColumn(tr("Valeur")) { Text($0.value).textSelection(.enabled) }
            }
            HStack {
                TextField(tr("Filtrer"), text: $filter).textFieldStyle(.roundedBorder).frame(maxWidth: 260)
                Spacer()
                Text(tr("\(rows.count) clés")).font(.caption).foregroundStyle(.secondary)
                Button(tr("Tout copier")) {
                    let text = rows.map { "\($0.key) = \($0.value)" }.joined(separator: "\n")
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                }
            }
            .padding(10)
        }
    }
}

// MARK: - UPS

struct UPSDetailView: View {
    var ups: UPSSnapshot

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                HStack(spacing: 40) {
                    Gauge(title: tr("Charge de l'onduleur"), value: ups.chargePercent.map { $0 / 100 },
                          caption: ups.onBattery == true ? tr("Sur batterie") : tr("Sur secteur"),
                          tint: ups.onBattery == true ? .orange : .green)
                    if let load = ups.loadPercent {
                        Gauge(title: tr("Charge électrique"), value: load / 100, caption: "", tint: load > 80 ? .red : .blue)
                    }
                }
                Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 9) {
                    row(tr("État"), ups.status.map(describeStatus))
                    row(tr("Autonomie"), ups.runtimeSeconds.map { Format.minutes($0 / 60) })
                    row(tr("Tension d'entrée"), ups.inputVoltage.map { String(format: "%.0f V", $0) })
                    row(tr("Tension de sortie"), ups.outputVoltage.map { String(format: "%.0f V", $0) })
                    row(tr("Tension de la batterie"), ups.batteryVoltage.map { String(format: "%.1f V", $0) })
                    row(tr("Date de la batterie"), ups.batteryDate)
                    Divider().gridCellColumns(2)
                    row(tr("Fabricant"), ups.manufacturer)
                    row(tr("Modèle"), ups.model)
                    row(tr("Numéro de série"), ups.serial)
                    row(tr("Source"), ups.source)
                }
                .frame(maxWidth: 560, alignment: .leading)
                DisclosureGroup(tr("Toutes les variables")) {
                    AdvancedView(raw: ups.raw).frame(height: 280)
                }
                .frame(maxWidth: 560)
            }
            .padding(24)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle(ups.name)
        .navigationSubtitle(ups.source)
    }

    @ViewBuilder
    func row(_ k: String, _ v: String?) -> some View {
        if let v {
            GridRow {
                Text(k).foregroundStyle(.secondary)
                Text(v).textSelection(.enabled)
            }
        }
    }

    /// NUT status flags (OL OB LB CHRG…) in plain words.
    func describeStatus(_ s: String) -> String {
        let words: [String: String] = [
            "OL": tr("sur secteur"), "OB": tr("sur batterie"), "LB": tr("batterie faible"), "HB": tr("batterie haute"),
            "RB": tr("batterie à remplacer"), "CHRG": tr("en charge"), "DISCHRG": tr("en décharge"), "BYPASS": tr("contournement"),
            "CAL": tr("étalonnage"), "OFF": tr("éteint"), "OVER": tr("surcharge"), "TRIM": tr("baisse la tension"),
            "BOOST": tr("remonte la tension"), "FSD": tr("arrêt forcé"),
        ]
        return s.split(separator: " ").map { words[String($0)] ?? String($0) }.joined(separator: ", ").capitalizedFirst
    }
}

// MARK: - Bluetooth accessories

struct PeripheralRow: View {
    var p: PeripheralSnapshot
    var via: String?

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 1) {
                Text(p.name)
                if let via {
                    Text(tr("par \(via)")).font(.caption2).foregroundStyle(.secondary)
                } else if !p.connected {
                    Text(tr("vu à \(p.timestamp.formatted(date: .omitted, time: .shortened))"))
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }
        } icon: {
            Image(systemName: p.symbol)
        }
        .badge(p.lowest.map { "\(Int($0)) %" } ?? "")
        .opacity(p.connected ? 1 : 0.6)
    }
}

struct PeripheralDetailView: View {
    var p: PeripheralSnapshot

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                HStack(spacing: 40) {
                    ForEach(p.parts, id: \.label) { part in
                        Gauge(title: PeripheralSnapshot.title(part: part.label),
                              value: part.value / 100, caption: "", tint: PeripheralDetailView.tint(part.value))
                    }
                }
                .padding(.top, 8)
                Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 9) {
                    row(tr("Type"), p.localizedType)
                    row(tr("Associé à"), p.host)
                    row(tr("État"), p.connected ? tr("Connecté") : tr("Non connecté, dernier niveau connu"))
                    row(tr("Adresse Bluetooth"), p.id)
                }
                .frame(maxWidth: 560, alignment: .leading)
                Text(tr("Relevé à \(p.timestamp.formatted(date: .omitted, time: .standard)). Un accessoire ne donne que son niveau : ni capacité, ni cycles, ni santé."))
                    .font(.caption).foregroundStyle(.tertiary)
            }
            .padding(24)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle(p.name)
        .navigationSubtitle("Bluetooth · \(p.host)")
    }

    static func tint(_ v: Double) -> Color { v < 15 ? .red : v < 30 ? .orange : .green }

    @ViewBuilder
    func row(_ k: String, _ v: String?) -> some View {
        if let v {
            GridRow {
                Text(k).foregroundStyle(.secondary)
                Text(v).textSelection(.enabled)
            }
        }
    }
}
