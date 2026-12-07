import Foundation

enum ConnectionMode: String, CaseIterable, Identifiable, Codable {
    case auto
    case lanOnly
    case relayOnly

    var id: String { rawValue }

    var title: String {
        switch self {
        case .auto: return "智能双通道"
        case .lanOnly: return "仅局域网"
        case .relayOnly: return "仅中转"
        }
    }

    var detail: String {
        switch self {
        case .auto: return "Wi-Fi 下优先局域网直连，不可达时无感切到中转"
        case .lanOnly: return "只允许局域网直连，探测失败即视为离线"
        case .relayOnly: return "只走中转 / 官方 Web 面板地址"
        }
    }
}

enum Channel: String, Codable {
    case lan
    case relay
    case offline

    var badgeText: String {
        switch self {
        case .lan: return "LAN"
        case .relay: return "RELAY"
        case .offline: return "OFFLINE"
        }
    }

    var isOnline: Bool { self != .offline }

    var localizedName: String {
        switch self {
        case .lan: return "局域网直连"
        case .relay: return "中转通道"
        case .offline: return "离线"
        }
    }
}
