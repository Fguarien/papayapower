import SwiftUI
import PapayaCore
import XCTest
@testable import PapayaPower

final class ChargeTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    private func reading(_ at: TimeInterval, amps: Double, charging: Bool, plugged: Bool = true, full: Bool = false, percent: Double = 48) -> BatterySnapshot {
        var b = BatterySnapshot(kind: .mac, deviceID: "t", deviceName: "t", timestamp: start.addingTimeInterval(at))
        b.voltage = 11_400; b.amperage = Int(amps * 1000)
        b.isCharging = charging; b.externalConnected = plugged; b.fullyCharged = full
        b.chargePercent = percent; b.adapterWatts = 85
        return b
    }

    /// The real case: 85 W announced, current swinging between +1.7 A and -4.3 A every minute.
    func testSwingingChargerIsSaidOnceAndStays() {
        var t = ChargeTracker(), seen: [ChargeStatus.State] = []
        var last = ChargeStatus(state: .measuring)
        for s in stride(from: 0.0, to: 1200, by: 10) {
            let charging = Int(s / 60) % 2 == 0
            last = t.add(reading(s, amps: charging ? 1.7 : -4.3, charging: charging))
            if seen.last != last.state { seen.append(last.state) }
        }
        XCTAssertEqual(last.state, .draining)
        XCTAssertLessThanOrEqual(seen.count, 3, "\(seen)")
        XCTAssertEqual(last.interruptions, 10)
        XCTAssertEqual(last.adapterWatts, 85)
        XCTAssertLessThan(last.averageWatts ?? 0, -10)
    }

    func testPluggingAndUnpluggingShowAtOnce() {
        var t = ChargeTracker()
        for s in stride(from: 0.0, to: 300, by: 10) { XCTAssertEqual(t.add(reading(s, amps: -1, charging: false, plugged: false)).state, .onBattery) }
        // The gauge still holds the current from before the charger was plugged in.
        XCTAssertEqual(t.add(reading(300, amps: -1, charging: false)).state, .measuring)
        for s in stride(from: 310.0, to: 600, by: 10) { _ = t.add(reading(s, amps: 3, charging: true)) }
        let charging = t.add(reading(600, amps: 3, charging: true))
        XCTAssertEqual(charging.state, .charging)
        XCTAssertEqual(charging.interruptions, 0)
        let out = t.add(reading(610, amps: -1, charging: false, plugged: false))
        XCTAssertEqual(out.state, .onBattery)
        XCTAssertEqual(out.interruptions, 0, "unplugging is not a fault")
        XCTAssertNil(out.adapterWatts)
    }

    func testFullAndPaused() {
        var full = ChargeTracker(), paused = ChargeTracker()
        XCTAssertEqual(full.add(reading(0, amps: 0, charging: false, full: true, percent: 100)).state, .full)
        XCTAssertEqual(paused.add(reading(0, amps: 0, charging: false, percent: 80)).state, .holding)
    }

    func testSleepForgetsTheAverage() {
        var t = ChargeTracker()
        for s in stride(from: 0.0, to: 300, by: 10) { _ = t.add(reading(s, amps: -4, charging: false)) }
        XCTAssertEqual(t.add(reading(4000, amps: 2, charging: true)).state, .charging)
    }

    func testPowerIsInWattsWithItsDirection() {
        XCTAssertEqual(ChargeBanner.flow(14.2), tr("\(14) W entrent dans la batterie"))
        XCTAssertEqual(ChargeBanner.flow(-85.4), tr("\(85) W sortent de la batterie"))
        XCTAssertNil(ChargeBanner.flow(0.2))
    }

    @MainActor func testBannerRenders() throws {
        let all: [ChargeStatus] = [
            .init(state: .draining, averageWatts: -38, interruptions: 7, adapterWatts: 85),
            .init(state: .charging, averageWatts: 41, adapterWatts: 85),
            .init(state: .measuring, averageWatts: -20, adapterWatts: 85),
            .init(state: .holding, adapterWatts: 85), .init(state: .full, adapterWatts: 85),
            .init(state: .onBattery, averageWatts: -12),
        ]
        try SocleRenderTests.render(VStack(spacing: 8) { ForEach(all.indices, id: \.self) { ChargeBanner(status: all[$0]) } }.padding(18),
                                    "charge", width: 340, height: 640)
    }
}
