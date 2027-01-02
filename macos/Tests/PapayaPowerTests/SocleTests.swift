import AppKit
import SwiftUI
import PapayaCore
import XCTest
@testable import PapayaPower

/// Same file in every app, except the imports. A forgotten key shows up in French, without an
/// error: only these tests see it.
final class SocleTests: XCTestCase {
    static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../..").standardized

    static func table(_ language: String) throws -> [String: String] {
        let data = try Data(contentsOf: root.appendingPathComponent("Resources/langues/\(language).lproj/Localizable.strings"))
        return try XCTUnwrap(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: String])
    }

    static func placeholders(_ s: String) -> [String] { s.matches(of: #/%(@|lld)/#).map { String($0.output.0) } }

    func testEveryLanguageHasEveryTextAndItsVariables() throws {
        let french = try Self.table("fr")
        XCTAssertGreaterThan(french.count, 60)
        for (language, _) in AppLanguage.all {
            let table = try Self.table(language)
            XCTAssertEqual(Set(table.keys), Set(french.keys), language)
            for (key, text) in table {
                XCTAssertFalse(text.isEmpty, "\(language): \(key)")
                XCTAssertEqual(Self.placeholders(text), Self.placeholders(key), "\(language): \(key)")
            }
        }
    }

    /// Every tr("…") without a variable is in the table.
    func testTextsInCodeAreTranslated() throws {
        let french = try Self.table("fr")
        let sources = Self.root.appendingPathComponent("Sources")
        let files = try XCTUnwrap(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil))
        var seen = 0
        for case let file as URL in files where file.pathExtension == "swift" {
            for m in try String(contentsOf: file, encoding: .utf8).matches(of: #/\btr\("([^"\\]*)"\)/#) {
                seen += 1
                XCTAssertNotNil(french[String(m.output.1)], "\(file.lastPathComponent): \(m.output.1)")
            }
        }
        XCTAssertGreaterThan(seen, 20)
    }

    func testHelpIsTranslatedAndComplete() throws {
        let french = try Self.table("fr")
        for topic in SocleApp.help {
            XCTAssertNotNil(french[topic.title], topic.title)
            for e in topic.entries {
                XCTAssertNotNil(french[e.name], e.name)
                XCTAssertNotNil(french[e.text], e.text)
            }
        }
        XCTAssertEqual(SocleApp.help.suffix(3).map(\.title), ["Réglages", "Confidentialité", "En cas de problème"])
        XCTAssertEqual(Set(SocleApp.help.map(\.id)).count, SocleApp.help.count)
    }

    func testContactLink() {
        XCTAssertEqual(AboutTab.mail(version: "1.0")?.absoluteString,
                       "mailto:contact@savethemall.eu?subject=\(SocleApp.name)%201.0")
    }

    func testJournalIsBounded() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        for i in 0..<100 { Journal.add("event \(i)", to: file, limit: 1000) }
        let text = try String(contentsOf: file, encoding: .utf8)
        XCTAssertLessThanOrEqual(text.utf8.count, 1000)
        XCTAssertTrue(text.hasSuffix("event 99\n"))
        XCTAssertTrue(text.hasPrefix("20"), "the first line is whole")
    }
}

/// Draws the views off screen. SOCLE_RENDER=<folder> keeps the pictures.
@MainActor final class SocleRenderTests: XCTestCase {
    static func render(_ view: some View, _ name: String, width: CGFloat, height: CGFloat) throws {
        // French is the key: another language shows at a glance what is not translated.
        let language = ProcessInfo.processInfo.environment["SOCLE_LANGUAGE"] ?? "en"
        let folder = SocleTests.root.appendingPathComponent("Resources/langues/\(language).lproj")
        AppLanguage.bundle = try XCTUnwrap(Bundle(url: folder))
        defer { AppLanguage.bundle = .main }
        for dark in [false, true] {
            let host = NSHostingView(rootView: view.frame(width: width, height: height).background(Color(nsColor: .windowBackgroundColor)))
            host.frame = NSRect(x: 0, y: 0, width: width, height: height)
            host.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
            let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.appearance = host.appearance
            window.contentView = host
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.3))
            let bitmap = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
            host.cacheDisplay(in: host.bounds, to: bitmap)
            guard let folder = ProcessInfo.processInfo.environment["SOCLE_RENDER"] else { continue }
            let file = URL(fileURLWithPath: folder).appendingPathComponent("\(name)-\(dark ? "dark" : "light").png")
            try XCTUnwrap(bitmap.representation(using: .png, properties: [:])).write(to: file)
        }
    }

    func testViewsRender() throws {
        try Self.render(GeneralTab(), "general", width: 560, height: 440)
        try Self.render(AboutTab(), "about", width: 560, height: 440)
        try Self.render(SocleHelpView(), "help", width: 860, height: 560)
        // No AppModel here: it would open the real history and announce this process on the network.
        try Self.render(NotificationSettings(), "notifications", width: 800, height: 380)
        var battery = BatterySnapshot(kind: .mac, deviceID: "test", deviceName: "Test")
        battery.chargePercent = 62; battery.currentCapacity = 2800; battery.fullChargeCapacity = 4500; battery.designCapacity = 5100
        battery.cycleCount = 212; battery.designCycleCount = 1000; battery.temperature = 29.5; battery.isCharging = true
        battery.externalConnected = true; battery.timeToFull = 65; battery.adapterWatts = 61
        battery.batteryManufactureDate = Date(timeIntervalSinceNow: -86_400 * 800)
        try Self.render(BatteryBars(b: battery), "bars", width: 340, height: 130)
        try Self.render(CompactBattery(b: battery, charge: ChargeStatus(state: .draining, averageWatts: -38, interruptions: 7, adapterWatts: 85)), "compact", width: 240, height: 480)
        try Self.render(OverviewView(s: battery, charge: ChargeStatus(state: .draining, averageWatts: -38, interruptions: 7, adapterWatts: 85)), "overview", width: 700, height: 760)
    }
}

/// PapayaPower only, not part of the shared file above.
final class PushgatewayTests: XCTestCase {
    /// The push carries a password: https everywhere, at home too. Only this very machine may use http.
    func testAddressMustBeEncrypted() throws {
        for ok in ["https://push.example.com", "HTTPS://10.0.0.5:9091", "http://localhost:9091", "http://127.0.0.1:9091"] {
            XCTAssertTrue(Pushgateway.isSafe(try XCTUnwrap(URL(string: ok))), ok)
        }
        for bad in ["http://pushgateway:9091", "http://10.0.0.5:9091", "http://100.64.0.5", "http://localhost.example.com", "ftp://localhost"] {
            XCTAssertFalse(Pushgateway.isSafe(try XCTUnwrap(URL(string: bad))), bad)
        }
    }
}
