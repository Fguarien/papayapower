import SwiftUI
import AppKit
import PapayaCore

/// The window that drops from the menu bar: three tabs, This Mac / History / iPhone & iPad,
/// plus Network when other computers or UPS units are around.
struct MenuBarContent: View {
    @EnvironmentObject var model: AppModel
    @AppStorage("menuTab") private var tab = "mac"

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                TabButton(id: "mac", title: tr("Ce Mac"), symbol: "waveform", tab: $tab)
                TabButton(id: "history", title: tr("Historique"), symbol: "archivebox.fill", tab: $tab)
                TabButton(id: "ios", title: "iPhone/iPad", symbol: "iphone", tab: $tab)
                if (model.isMaster && !model.peers.isEmpty) || !model.ups.isEmpty {
                    TabButton(id: "network", title: tr("Réseau"), symbol: "network", tab: $tab)
                }
            }
            .padding(.top, 10)
            .padding(.bottom, 6)
            Divider()
            Group {
                switch tab {
                case "history": MenuHistoryTab()
                case "ios": MenuIOSTab()
                case "network": MenuNetworkTab()
                default: MenuMacTab()
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            Divider()
            MenuFooter()
        }
        .frame(width: 340)
    }
}

struct TabButton: View {
    var id: String
    var title: String
    var symbol: String
    @Binding var tab: String

    var body: some View {
        Button { tab = id } label: {
            VStack(spacing: 3) {
                Image(systemName: symbol).font(.system(size: 22)).frame(height: 26)
                Text(title).font(.system(size: 11))
            }
            .frame(width: 76, height: 50)
            .foregroundStyle(tab == id ? Color.accentColor : Color.secondary)
            .background(RoundedRectangle(cornerRadius: 7).fill(tab == id ? Color.secondary.opacity(0.12) : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Green bar with the value written in its middle.
struct ValueBar: View {
    var fraction: Double?          // 0…1 (clamped for drawing; label shows the real value)
    var label: String
    var tint: Color

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 3).fill(Color.secondary.opacity(0.18))
                RoundedRectangle(cornerRadius: 3).fill(tint)
                    .frame(width: g.size.width * min(1, max(0, fraction ?? 0)))
                Text(label).font(.system(size: 12, weight: .semibold)).monospacedDigit()
                    .frame(maxWidth: .infinity)
                    .foregroundStyle(.primary)
            }
        }
        .frame(height: 20)
    }
}

struct InfoRow: View {
    var key: String
    var value: String?
    var body: some View {
        HStack {
            Text(key).foregroundStyle(.secondary)
            Spacer()
            Text(value ?? tr("Inconnu")).foregroundStyle(value == nil ? .tertiary : .primary)
                .textSelection(.enabled)
        }
        .font(.system(size: 12))
    }
}

enum Fmt {
    static let day: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func date(_ d: Date?) -> String? { d.map { day.string(from: $0) } }

    static func months(since d: Date?) -> String? {
        guard let d else { return nil }
        let m = Calendar.current.dateComponents([.month], from: d, to: Date()).month ?? 0
        return tr("\(m) mois")
    }

    static func mah(_ v: Int?) -> String? {
        v.map { NumberFormatter.localizedString(from: NSNumber(value: $0), number: .decimal) + " mAh" }
    }

    /// One scale for every health ring and bar: red < 60 %, orange < 80 %, papaya up to 95 %,
    /// green above 95 % (a battery as good as new).
    static func healthTint(_ h: Double?) -> Color {
        guard let h else { return .gray }
        return h < 0.6 ? .red : h < 0.8 ? .orange : h <= 0.95 ? Color(red: 0.95, green: 0.55, blue: 0.15) : .green
    }

    static func chargeTint(_ c: Double?) -> Color {
        guard let c else { return .gray }
        return c < 10 ? .red : c < 20 ? .orange : .green
    }
}

// MARK: - This Mac

struct MenuMacTab: View {
    @EnvironmentObject var model: AppModel
    @State private var macInfo = false
    @State private var batteryInfo = false
    let machine = MachineInfo.current

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 14) {
                Image(nsImage: NSImage(named: NSImage.computerName) ?? NSImage())
                    .resizable().frame(width: 64, height: 64)
                VStack(alignment: .leading, spacing: 2) {
                    Text(machine.displayName).font(.system(size: 17, weight: .semibold))
                    if let m = machine.marketingName, m != machine.displayName {
                        Text(m).font(.system(size: 12)).foregroundStyle(.secondary)
                    }
                }
            }
            InfoRow(key: tr("Identifiant du modèle"), value: machine.model)
            InfoRow(key: tr("Date de fabrication"), value: Fmt.date(machine.manufactureDate))
            HStack {
                Button(tr("Infos du Mac…")) { macInfo = true }
                    .popover(isPresented: $macInfo, arrowEdge: .bottom) { MacInfoPopover() }
                Spacer()
                Button(tr("Infos batterie…")) { batteryInfo = true }
                    .disabled(model.mac == nil)
                    .popover(isPresented: $batteryInfo, arrowEdge: .bottom) {
                        if let b = model.mac { BatteryInfoPopover(b: b) }
                    }
            }
            .controlSize(.small)
            .padding(.vertical, 4)

            if let b = model.mac {
                if let c = model.charge { ChargeBanner(status: c) }
                BatteryBars(b: b)
                InfoRow(key: tr("Capacité à pleine charge"), value: Fmt.mah(b.fullChargeCapacity))
                InfoRow(key: tr("Capacité d'origine"), value: Fmt.mah(b.designCapacity))
                InfoRow(key: tr("Date de fabrication"), value: Fmt.date(b.batteryManufactureDate))
                InfoRow(key: tr("Cycles de charge"), value: b.cycleCount.map(String.init))
                InfoRow(key: tr("Température de la batterie"), value: b.temperature.map { String(format: "%.1f °C", $0) })
                InfoRow(key: tr("Dernier relevé"), value: b.batteryWatts.map { ChargeBanner.flow($0) ?? tr("Aucun courant") })
                InfoRow(key: tr("Mode économie d'énergie"),
                        value: ProcessInfo.processInfo.isLowPowerModeEnabled ? tr("Activé") : tr("Désactivé"))
            } else {
                VStack(spacing: 6) {
                    Image(systemName: "powerplug").font(.system(size: 26)).foregroundStyle(.secondary)
                    Text(tr("Ce Mac n'a pas de batterie")).font(.system(size: 13, weight: .medium))
                    if let u = model.ups.first {
                        Text("\(u.name) : \(u.chargePercent.map { "\(Int($0)) %" } ?? "?") · \(u.onBattery == true ? tr("sur batterie") : tr("sur secteur"))")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
            }
            if !model.peripherals.isEmpty {
                Divider().padding(.vertical, 2)
                Text("Bluetooth").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
                ForEach(model.peripherals) { PeripheralBars(p: $0) }
            }
        }
    }
}

/// One Bluetooth accessory: a bar per battery (main, or left / right / case for earbuds).
struct PeripheralBars: View {
    var p: PeripheralSnapshot
    var via: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Label(via.map { tr("\(p.name) · par \($0)") } ?? p.name, systemImage: p.symbol)
                    .font(.system(size: 12, weight: .medium)).lineLimit(1)
                Spacer()
                if !p.connected {
                    Text(tr("non connecté")).font(.caption2).foregroundStyle(.tertiary)
                }
            }
            HStack(spacing: 6) {
                ForEach(p.parts, id: \.label) { part in
                    ValueBar(fraction: part.value / 100,
                             label: (part.label.isEmpty ? "" : PeripheralSnapshot.title(part: part.label) + " ") + "\(Int(part.value.rounded()))%",
                             tint: Fmt.chargeTint(part.value))
                }
            }
        }
        .opacity(p.connected ? 1 : 0.6)
    }
}

struct BatteryBars: View {
    var b: BatterySnapshot
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(tr("Charge de la batterie")).font(.system(size: 12)).foregroundStyle(.secondary)
                Spacer()
                Text(Fmt.mah(b.currentCapacity) ?? "").font(.system(size: 12))
            }
            ValueBar(fraction: b.chargePercent.map { $0 / 100 },
                     label: b.chargePercent.map { "\(Int($0.rounded()))%" } ?? "—",
                     tint: Fmt.chargeTint(b.chargePercent))
            Text(tr("Santé de la batterie")).font(.system(size: 12)).foregroundStyle(.secondary).padding(.top, 4)
            ValueBar(fraction: b.health, label: b.health.map { String(format: "%.1f%%", $0 * 100) } ?? "—",
                     tint: Fmt.healthTint(b.health))
        }
    }
}

struct MacInfoPopover: View {
    @ShowDetails private var showDetails
    let m = MachineInfo.current
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(tr("Informations du Mac")).font(.headline)
            InfoRow(key: tr("Identifiant du modèle"), value: m.model)
            InfoRow(key: tr("Modèle"), value: m.marketingName ?? m.displayName)
            InfoRow(key: tr("Date de fabrication"), value: Fmt.date(m.manufactureDate))
            InfoRow(key: tr("Âge"), value: Fmt.months(since: m.manufactureDate))
            InfoRow(key: tr("Numéro de série"), value: m.serial)
            InfoRow(key: tr("Version du système"), value: m.osVersion)
            Button(tr("Plus de détails…")) {
                showDetails(.mac)
            }
            .frame(maxWidth: .infinity)
        }
        .padding(16)
        .frame(width: 320)
    }
}

struct BatteryInfoPopover: View {
    @ShowDetails private var showDetails
    var b: BatterySnapshot
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(tr("Informations de la batterie")).font(.headline)
            InfoRow(key: tr("Fabricant"), value: b.batteryManufacturer)
            InfoRow(key: tr("Modèle"), value: b.batteryModel)
            InfoRow(key: tr("Date de fabrication"), value: Fmt.date(b.batteryManufactureDate))
            InfoRow(key: tr("Âge"), value: Fmt.months(since: b.batteryManufactureDate))
            InfoRow(key: tr("Cycles de charge"), value: b.cycleCount.map { c in b.designCycleCount.map { tr("\(c) sur \($0)") } ?? "\(c)" })
            InfoRow(key: tr("Numéro de série"), value: b.batterySerial)
            InfoRow(key: tr("Température de la batterie"), value: b.temperature.map { String(format: "%.1f °C", $0) })
            InfoRow(key: tr("Adaptateur secteur"), value: b.adapterWatts.map { tr("Adaptateur de \($0) W") } ?? (b.externalConnected == false ? tr("Non connecté") : nil))
            Button(tr("Détails depuis l'origine…")) {
                showDetails(.mac)
            }
            .frame(maxWidth: .infinity)
        }
        .padding(16)
        .frame(width: 320)
    }
}

// MARK: - History

struct MenuHistoryTab: View {
    @EnvironmentObject var model: AppModel
    @ShowDetails private var showDetails

    struct Month: Identifiable {
        var id: String { device + period }
        var device: String
        var period: String
        var health: Double?
        var cycles: Int?
    }

    var groups: [(name: String, months: [Month])] {
        _ = model.historyRevision
        guard let h = model.history else { return [] }
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM"
        return h.devices().map { d in
            let entries = h.entries(deviceID: d.id, limit: 5000)
            let byMonth = Dictionary(grouping: entries) { f.string(from: $0.timestamp) }
            let months = byMonth.keys.sorted(by: >).map { k -> Month in
                let es = byMonth[k]!
                let hs = es.compactMap(\.health)
                return Month(device: d.id, period: k,
                             health: hs.isEmpty ? nil : hs.reduce(0, +) / Double(hs.count),
                             cycles: es.compactMap(\.cycleCount).max())
            }
            let model = entries.first?.snapshot.flatMap { $0.marketingName ?? $0.model }
            return (name: d.name + (model.map { " (\($0))" } ?? ""), months: months)
        }
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text(tr("Période")).frame(maxWidth: .infinity, alignment: .leading)
                Text(tr("Santé moy.")).frame(width: 80, alignment: .trailing)
                Text(tr("Cycles")).frame(width: 60, alignment: .trailing)
            }
            .font(.system(size: 12, weight: .semibold))
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(groups, id: \.name) { g in
                        DisclosureGroup {
                            ForEach(g.months) { m in
                                HStack {
                                    Text(m.period).frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 18)
                                    Text(m.health.map { String(format: "%.0f%%", $0 * 100) } ?? "—").frame(width: 80, alignment: .trailing)
                                    Text(m.cycles.map(String.init) ?? "—").frame(width: 60, alignment: .trailing)
                                }
                                .font(.system(size: 12)).monospacedDigit()
                            }
                        } label: {
                            Text(g.name).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                    if groups.isEmpty {
                        Text(tr("Aucun relevé enregistré.")).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .frame(height: 330)
            Button(tr("Ouvrir l'historique")) {
                showDetails(.history)
            }
            .controlSize(.small)
        }
    }
}

// MARK: - iPhone / iPad

struct MenuIOSTab: View {
    @EnvironmentObject var model: AppModel
    @State private var selected: String?
    @State private var info = false

    var body: some View {
        if model.ios.isEmpty {
            VStack(spacing: 10) {
                Spacer()
                if model.iosScanning { ProgressView().controlSize(.small) }
                Image(systemName: "iphone.radiowaves.left.and.right").font(.system(size: 34)).foregroundStyle(.secondary)
                Text(tr("Branchez un iPhone\nou un iPad en USB")).multilineTextAlignment(.center)
                Text(tr("Les appareils qui font confiance à ce Mac et dont la synchro Wi-Fi est active apparaissent aussi ici."))
                    .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                Button(tr("Chercher de nouveau")) { model.scanIOS() }.controlSize(.small).disabled(model.iosScanning)
                Spacer()
            }
            .frame(height: 380)
        } else {
            let d = model.ios.first { $0.deviceID == selected } ?? model.ios[0]
            VStack(alignment: .leading, spacing: 10) {
                if model.ios.count > 1 {
                    Picker("", selection: Binding(get: { d.deviceID }, set: { selected = $0 })) {
                        ForEach(model.ios, id: \.deviceID) { Text($0.deviceName).tag($0.deviceID) }
                    }
                    .labelsHidden()
                }
                HStack(spacing: 14) {
                    Image(systemName: d.model?.hasPrefix("iPad") == true ? "ipad" : "iphone")
                        .font(.system(size: 44)).frame(width: 64, height: 64)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(d.deviceName).font(.system(size: 17, weight: .semibold))
                        Text([d.model, d.osVersion].compactMap { $0 }.joined(separator: " · "))
                            .font(.system(size: 12)).foregroundStyle(.secondary)
                        Text(d.raw["Interface"] ?? "").font(.caption2).foregroundStyle(.tertiary)
                    }
                }
                Button(tr("Infos batterie…")) { info = true }
                    .controlSize(.small)
                    .popover(isPresented: $info, arrowEdge: .bottom) { BatteryInfoPopover(b: d) }
                BatteryBars(b: d)
                InfoRow(key: tr("Capacité à pleine charge"), value: Fmt.mah(d.fullChargeCapacity))
                InfoRow(key: tr("Capacité d'origine"), value: Fmt.mah(d.designCapacity))
                InfoRow(key: tr("Cycles de charge"), value: d.cycleCount.map(String.init))
                InfoRow(key: tr("Température de la batterie"), value: d.temperature.map { String(format: "%.1f °C", $0) })
                InfoRow(key: tr("État"), value: d.isCharging == true ? tr("En charge") : d.externalConnected == true ? tr("Sur secteur") : tr("Sur batterie"))
                InfoRow(key: tr("Numéro de série"), value: d.deviceSerial)
            }
        }
    }
}

// MARK: - Network (other computers, UPS)

struct MenuNetworkTab: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(model.ups) { u in
                    VStack(alignment: .leading, spacing: 4) {
                        Label(tr("Onduleur · \(u.name)"), systemImage: u.onBattery == true ? "bolt.slash" : "powerplug")
                            .font(.system(size: 13, weight: .semibold))
                        ValueBar(fraction: u.chargePercent.map { $0 / 100 },
                                 label: u.chargePercent.map { "\(Int($0))%" } ?? "—",
                                 tint: u.onBattery == true ? .orange : .green)
                        Text([u.onBattery == true ? tr("Sur batterie") : tr("Sur secteur"),
                              u.runtimeSeconds.map { tr("autonomie \(Format.minutes($0 / 60))") },
                              u.loadPercent.map { tr("charge \(Int($0)) %") }].compactMap { $0 }.joined(separator: " · "))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                ForEach(model.isMaster ? model.peers : []) { p in
                    if let r = p.readings {
                        ForEach(r.batteries, id: \.deviceID) { b in
                            VStack(alignment: .leading, spacing: 4) {
                                Label(b.kind == .mac ? "\(p.name) · \(b.marketingName ?? b.deviceName)" : tr("\(b.deviceName) · par \(p.name)"),
                                      systemImage: b.kind == .ios ? "iphone" : "laptopcomputer")
                                    .font(.system(size: 13, weight: .semibold)).lineLimit(1)
                                ValueBar(fraction: b.chargePercent.map { $0 / 100 },
                                         label: b.chargePercent.map { "\(Int($0.rounded()))%" } ?? "—",
                                         tint: Fmt.chargeTint(b.chargePercent))
                                Text([b.health.map { tr("santé \(String(format: "%.1f", $0 * 100)) %") },
                                      b.cycleCount.map { tr("\($0) cycles") },
                                      b.temperature.map { String(format: "%.1f °C", $0) }].compactMap { $0 }.joined(separator: " · "))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        ForEach(r.ups) { u in
                            Label("\(u.name) · \(p.name) : \(u.chargePercent.map { "\(Int($0)) %" } ?? "?")",
                                  systemImage: "powerplug").font(.caption)
                        }
                        ForEach(r.peripherals ?? []) { PeripheralBars(p: $0, via: p.name) }
                    } else {
                        Label("\(p.name) — \(p.error ?? tr("connexion…"))", systemImage: "wifi.exclamationmark")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .frame(height: 380)
    }
}

struct MenuFooter: View {
    @ShowDetails private var showDetails

    var body: some View {
        HStack {
            Button {
                showDetails()
            } label: { Label(tr("Plus de détails…"), systemImage: "macwindow") }
            Spacer()
            SettingsButton()
            HelpButton()
            Button { NSApp.terminate(nil) } label: { Image(systemName: "power") }.help(tr("Quitter"))
        }
        .buttonStyle(.borderless)
        .font(.system(size: 12))
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }
}
