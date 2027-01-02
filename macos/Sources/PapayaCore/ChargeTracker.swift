import Foundation

/// What the charger really does for the battery, over a few minutes instead of one reading.
public struct ChargeStatus: Equatable, Sendable {
    public enum State: String, Sendable {
        /// Plugged in for too short a time to judge: the gauge only refreshes about once a minute.
        case measuring
        case charging
        /// Plugged in, yet more energy leaves the battery than enters it.
        case draining
        /// Plugged in, almost no current either way (charge limit, optimised charging).
        case holding
        case full
        case onBattery
    }

    public var state: State
    /// Average battery power in watts: positive goes in, negative comes out.
    public var averageWatts: Double?
    /// Times charging stopped in the last hour while the charger stayed plugged in.
    public var interruptions: Int
    /// What the charger announces, not what the battery receives.
    public var adapterWatts: Int?

    /// The time to show next to this state, so both always agree.
    public func remaining(_ b: BatterySnapshot) -> (toFull: Bool, minutes: Int?)? {
        switch state {
        case .charging: return (true, b.timeToFull)
        case .draining, .onBattery: return (false, b.timeToEmpty)
        case .measuring, .holding, .full: return nil
        }
    }

    public init(state: State, averageWatts: Double? = nil, interruptions: Int = 0, adapterWatts: Int? = nil) {
        self.state = state
        self.averageWatts = averageWatts
        self.interruptions = interruptions
        self.adapterWatts = adapterWatts
    }
}

/// Turns successive readings into a `ChargeStatus` that does not flicker.
public struct ChargeTracker: Sendable {
    static let window: TimeInterval = 300
    /// Before this, a falling battery may only be the reading taken before the charger was plugged in.
    static let settling: TimeInterval = 90
    /// A longer gap means sleep: what was measured before says nothing about now.
    static let maxGap: TimeInterval = 180
    static let hour: TimeInterval = 3600
    /// Below this, in watts, the current is noise.
    static let idle = 1.0

    private struct Sample: Sendable { var time: Date; var watts: Double }
    private struct Last: Sendable { var time: Date; var plugged: Bool; var charging: Bool }

    private var samples: [Sample] = []
    private var cuts: [Date] = []
    private var since: Date?
    private var last: Last?
    private var state: ChargeStatus.State?

    public init() {}

    public mutating func add(_ b: BatterySnapshot) -> ChargeStatus {
        let now = b.timestamp, plugged = b.externalConnected == true, charging = b.isCharging == true
        let resumed = last.map { now.timeIntervalSince($0.time) > Self.maxGap || now < $0.time } ?? true
        if resumed || last?.plugged != plugged {
            samples = []
            since = now
            state = nil
        } else if plugged, last?.charging == true, !charging, b.fullyCharged != true, (b.chargePercent ?? 0) < 95 {
            cuts.append(now)
        }
        last = Last(time: now, plugged: plugged, charging: charging)
        cuts.removeAll { now.timeIntervalSince($0) > Self.hour || $0 > now }
        samples.removeAll { now.timeIntervalSince($0.time) > Self.window }
        if let w = b.batteryWatts { samples.append(Sample(time: now, watts: w)) }

        let mean = samples.isEmpty ? nil : samples.map(\.watts).reduce(0, +) / Double(samples.count)
        let next = judge(b, plugged: plugged, charging: charging, mean: mean, elapsed: now.timeIntervalSince(since ?? now))
        state = next
        return ChargeStatus(state: next, averageWatts: mean, interruptions: cuts.count, adapterWatts: plugged ? b.adapterWatts : nil)
    }

    private func judge(_ b: BatterySnapshot, plugged: Bool, charging: Bool, mean: Double?, elapsed: TimeInterval) -> ChargeStatus.State {
        guard plugged else { return .onBattery }
        // No current reading: macOS's own word is all there is.
        guard let mean else { return b.fullyCharged == true ? .full : charging ? .charging : .holding }
        if mean < -Self.idle, elapsed < Self.settling { return .measuring }
        if b.fullyCharged == true, mean > -Self.idle { return .full }
        if samples.allSatisfy({ abs($0.watts) < Self.idle }) { return charging ? .charging : .holding }
        if mean > Self.idle { return .charging }
        if mean < -Self.idle { return .draining }
        // Near zero, keep the previous word rather than flip at each reading.
        if let state, state == .charging || state == .draining { return state }
        return .holding
    }
}
