import Foundation

/// Battery level of a Bluetooth accessory (keyboard, mouse, trackpad, headphones…).
/// Accessories only report a percentage: no capacity, no cycle count, no health.
public struct PeripheralSnapshot: Codable, Equatable, Sendable, Identifiable {
    public var id: String                     // Bluetooth address
    public var name: String
    public var type: String                   // keyboard, mouse, trackpad, headphones, headset, gamepad, other
    public var host: String                   // the computer it is paired with
    public var timestamp: Date
    public var percent: Double?               // main battery (single-battery accessories)
    public var left: Double?                  // earbuds
    public var right: Double?
    public var caseLevel: Double?             // earbuds case
    public var connected: Bool

    public init(id: String, name: String, type: String, host: String, timestamp: Date = Date(),
                percent: Double? = nil, left: Double? = nil, right: Double? = nil,
                caseLevel: Double? = nil, connected: Bool = true) {
        self.id = id
        self.name = name
        self.type = type
        self.host = host
        self.timestamp = timestamp
        self.percent = percent
        self.left = left
        self.right = right
        self.caseLevel = caseLevel
        self.connected = connected
    }

    /// The lowest level of the parts in use (the case does not count): what decides whether
    /// the accessory needs charging.
    public var lowest: Double? {
        [percent, left, right].compactMap { $0 }.min() ?? caseLevel
    }

    /// Every reported level, labelled ("" for the main battery).
    public var parts: [(label: String, value: Double)] {
        var out: [(String, Double)] = []
        if let percent { out.append(("", percent)) }
        if let left { out.append(("left", left)) }
        if let right { out.append(("right", right)) }
        if let caseLevel { out.append(("case", caseLevel)) }
        return out
    }

    public var symbol: String {
        switch type {
        case "keyboard": return "keyboard"
        case "mouse": return "computermouse"
        case "trackpad": return "rectangle.and.hand.point.up.left"
        case "headphones", "headset": return "headphones"
        case "gamepad": return "gamecontroller"
        default: return "dot.radiowaves.left.and.right"
        }
    }

    /// "62 %" or "L 80 % · R 75 % · case 40 %".
    public var summary: String {
        if parts.isEmpty { return "level not reported" }
        return parts.map { p -> String in
            let label = p.label.isEmpty ? "" : p.label == "case" ? "case " : p.label.prefix(1).uppercased() + " "
            return label + Format.percent(p.value, digits: 0)
        }.joined(separator: " · ")
    }
}

/// Bluetooth accessories paired with this Mac, read from `system_profiler SPBluetoothDataType`
/// (the source of the Bluetooth menu: Apple and third-party HID devices, AirPods-style
/// left/right/case levels). Takes about a second — call it off the main thread.
public enum BluetoothPeripherals {
    public static func read(host: String = MachineInfo.current.hostName) -> [PeripheralSnapshot] {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/sbin/system_profiler")
        p.arguments = ["SPBluetoothDataType", "-json"]
        let out = Pipe()
        p.standardOutput = out
        p.standardError = FileHandle.nullDevice
        do { try p.run() } catch { return [] }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return parse(data, host: host)
    }

    /// Pure, so it can be tested on a captured reply.
    public static func parse(_ data: Data, host: String, now: Date = Date()) -> [PeripheralSnapshot] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let controllers = root["SPBluetoothDataType"] as? [[String: Any]] else { return [] }
        var out: [PeripheralSnapshot] = []
        for c in controllers {
            for (key, connected) in [("device_connected", true), ("device_not_connected", false)] {
                for entry in c[key] as? [[String: Any]] ?? [] {
                    for (name, value) in entry {
                        guard let d = value as? [String: Any] else { continue }
                        let main = level(d["device_batteryLevelMain"]) ?? level(d["device_batteryLevel"])
                        let left = level(d["device_batteryLevelLeft"])
                        let right = level(d["device_batteryLevelRight"])
                        let cs = level(d["device_batteryLevelCase"])
                        // A connected accessory stays listed even when macOS publishes no level
                        // (Logitech MX Keys S: the level comes and goes); a disconnected one without
                        // a last known level tells nothing.
                        guard connected || main != nil || left != nil || right != nil || cs != nil else { continue }
                        out.append(PeripheralSnapshot(
                            id: d["device_address"] as? String ?? name, name: name,
                            type: normalizedType(d["device_minorType"] as? String), host: host, timestamp: now,
                            percent: main, left: left, right: right, caseLevel: cs, connected: connected))
                    }
                }
            }
        }
        return out.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    /// Connected accessories without a level get the one `ble-batterie` reads over Bluetooth LE
    /// (GATT Battery Service; Rust helper in Contents/Helpers, parc-tools). Matched by name.
    public static func fillFromBLE(_ list: [PeripheralSnapshot]) -> [PeripheralSnapshot] {
        guard list.contains(where: { $0.connected && $0.parts.isEmpty }),
              case let helper = Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/ble-batterie"),
              FileManager.default.isExecutableFile(atPath: helper.path) else { return list }
        let p = Process()
        p.executableURL = helper
        let out = Pipe()
        p.standardOutput = out
        p.standardError = FileHandle.nullDevice
        do { try p.run() } catch { return list }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        guard p.terminationStatus == 0,
              let items = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return list }
        var levels: [String: Double] = [:]
        for i in items { if let n = i["name"] as? String, let v = level(i["percent"]) { levels[n.lowercased()] = v } }
        return list.map { p in
            guard p.connected, p.parts.isEmpty, let v = levels[p.name.lowercased()] else { return p }
            var q = p
            q.percent = v
            return q
        }
    }

    /// "85%" / "85 %" / 85 → 85.
    static func level(_ v: Any?) -> Double? {
        if let n = v as? NSNumber { return n.doubleValue }
        guard let s = v as? String else { return nil }
        let digits = s.filter { $0.isNumber || $0 == "." }
        guard let d = Double(digits), (0...100).contains(d) else { return nil }
        return d
    }

    public static func normalizedType(_ minor: String?) -> String {
        let m = (minor ?? "").lowercased()
        if m.contains("keyboard") { return "keyboard" }
        if m.contains("mouse") { return "mouse" }
        if m.contains("trackpad") || m.contains("touchpad") { return "trackpad" }
        if m.contains("headset") { return "headset" }
        if m.contains("headphone") || m.contains("ear") { return "headphones" }
        if m.contains("game") || m.contains("joystick") { return "gamepad" }
        return "other"
    }
}
