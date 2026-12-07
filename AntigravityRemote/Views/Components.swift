import SwiftUI
import UIKit

struct ChannelBadge: View {
    let channel: Channel
    let latencyMs: Int?

    private var tint: Color {
        switch channel {
        case .lan: return Color.green
        case .relay: return Color.blue
        case .offline: return Color.red
        }
    }

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(tint)
                .frame(width: 7, height: 7)
            Text(channel.badgeText)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundColor(tint)
            if channel == .lan, let latency = latencyMs {
                Text(String(latency) + "ms")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundColor(Color(UIColor.secondaryLabel))
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(tint.opacity(0.14))
        .clipShape(Capsule())
    }
}

struct ThinProgressBar: View {
    var progress: Double

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Color(UIColor.tertiarySystemFill)
                Rectangle()
                    .fill(Color.accentColor)
                    .frame(width: max(0.0, min(1.0, progress)) * geometry.size.width)
            }
        }
        .frame(height: 2)
    }
}

struct InfoRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .foregroundColor(Color(UIColor.secondaryLabel))
            Spacer(minLength: 12)
            Text(value)
                .multilineTextAlignment(.trailing)
                .foregroundColor(Color(UIColor.label))
        }
        .font(.footnote)
    }
}

struct ToolButton: View {
    let systemName: String
    var enabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 17, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: 42)
                .foregroundColor(enabled ? Color(UIColor.label) : Color(UIColor.tertiaryLabel))
        }
        .disabled(!enabled)
    }
}
