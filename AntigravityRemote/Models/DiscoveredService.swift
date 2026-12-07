import Foundation

struct DiscoveredService: Identifiable, Equatable, Hashable {
    let id: String
    let name: String
    let type: String
    let host: String
    let port: Int
    let txt: [String: String]

    var isAntigravity: Bool {
        let loweredName = name.lowercased()
        let loweredType = type.lowercased()
        if loweredName.contains("antigravity") { return true }
        if loweredType.contains("_antigravity") { return true }
        let keys = ["app", "service", "product", "name"]
        for key in keys {
            if let value = txt[key]?.lowercased(), value.contains("antigravity") {
                return true
            }
        }
        return false
    }

    var urlString: String {
        "http://" + host + ":" + String(port)
    }

    var httpsURLString: String {
        "https://" + host + ":" + String(port)
    }

    var txtSummary: String {
        guard !txt.isEmpty else { return "无 TXT 记录" }
        return txt.keys.sorted().map { key in
            key + "=" + (txt[key] ?? "")
        }.joined(separator: " | ")
    }
}
