import SwiftUI
import PapayaCore

/// Is the charger really charging this Mac? The answer in words, first thing in every view.
struct ChargeBanner: View {
    var status: ChargeStatus

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol).font(.system(size: 24, weight: .semibold)).foregroundStyle(tint).frame(width: 32)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 16, weight: .bold))
                if let flow = Self.flow(status.averageWatts), status.state != .measuring {
                    Text(flow)
                    Text(tr("Moyenne sur 5 minutes")).foregroundStyle(.secondary)
                }
                if status.state == .draining {
                    Text(tr("Le Mac consomme plus que ce que le chargeur lui apporte."))
                }
                if let w = status.adapterWatts { Text(tr("Chargeur annoncé : \(w) W")).foregroundStyle(.secondary) }
                if status.interruptions > 0 { Text(tr("Coupures de charge depuis une heure : \(status.interruptions)")) }
            }
            .font(.system(size: 12))
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 8).fill(tint.opacity(0.14)))
        .accessibilityElement(children: .combine)
    }

    /// "14 W entrent dans la batterie", or nil when the current is negligible or unknown.
    static func flow(_ watts: Double?) -> String? {
        guard let watts, abs(watts) >= 1 else { return nil }
        let w = Int(abs(watts).rounded())
        return watts > 0 ? tr("\(w) W entrent dans la batterie") : tr("\(w) W sortent de la batterie")
    }

    private var title: String {
        switch status.state {
        case .measuring: return tr("Branché, mesure en cours…")
        case .charging: return tr("En charge")
        case .draining: return tr("Branché, mais la batterie se vide")
        case .holding: return tr("Branché, charge en pause")
        case .full: return tr("Branché, batterie pleine")
        case .onBattery: return tr("Sur batterie")
        }
    }

    private var symbol: String {
        switch status.state {
        case .measuring: return "hourglass"
        case .charging: return "bolt.fill"
        case .draining: return "exclamationmark.triangle.fill"
        case .holding: return "pause.circle.fill"
        case .full: return "checkmark.circle.fill"
        case .onBattery: return "battery.50"
        }
    }

    private var tint: Color {
        switch status.state {
        case .charging, .full: return .green
        case .draining: return .orange
        case .measuring, .holding, .onBattery: return .gray
        }
    }
}
