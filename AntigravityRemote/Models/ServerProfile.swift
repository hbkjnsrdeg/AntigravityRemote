import Foundation

struct ServerProfile: Codable, Identifiable, Equatable {
    var id: UUID
    var name: String
    var lanURL: String
    var relayURL: String
    var healthPath: String
    var trustSelfSigned: Bool
    var desktopUA: Bool

    init(id: UUID = UUID(),
         name: String,
         lanURL: String,
         relayURL: String = "https://antigravity.google",
         healthPath: String = "/",
         trustSelfSigned: Bool = true,
         desktopUA: Bool = false) {
        self.id = id
        self.name = name
        self.lanURL = lanURL
        self.relayURL = relayURL
        self.healthPath = healthPath
        self.trustSelfSigned = trustSelfSigned
        self.desktopUA = desktopUA
    }

    static func makeDefault() -> ServerProfile {
        ServerProfile(name: "本机 Antigravity",
                      lanURL: "http://192.168.1.100:8000",
                      relayURL: "https://antigravity.google",
                      healthPath: "/",
                      trustSelfSigned: true,
                      desktopUA: false)
    }

    static func makeSamples() -> [ServerProfile] {
        [
            ServerProfile(name: "本机 Antigravity",
                          lanURL: "http://192.168.1.100:8000",
                          relayURL: "https://antigravity.google",
                          healthPath: "/",
                          trustSelfSigned: true,
                          desktopUA: false),
            ServerProfile(name: "NAS 中转",
                          lanURL: "https://192.168.1.20:8443",
                          relayURL: "https://antigravity.google",
                          healthPath: "/health",
                          trustSelfSigned: true,
                          desktopUA: true)
        ]
    }

    static func sanitizeBase(_ raw: String) -> String {
        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return "" }
        let lower = value.lowercased()
        if !lower.hasPrefix("http://") && !lower.hasPrefix("https://") {
            value = "http://" + value
        }
        while value.hasSuffix("/") {
            value.removeLast()
        }
        return value
    }

    static func join(base: String, path: String) -> URL? {
        let cleanedBase = sanitizeBase(base)
        guard !cleanedBase.isEmpty, var components = URLComponents(string: cleanedBase) else {
            return nil
        }
        var trimmedPath = path.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedPath.isEmpty { trimmedPath = "/" }
        if !trimmedPath.hasPrefix("/") { trimmedPath = "/" + trimmedPath }
        components.path = trimmedPath
        components.query = nil
        components.fragment = nil
        return components.url
    }

    func lanProbeURL() -> URL? {
        ServerProfile.join(base: lanURL, path: healthPath)
    }

    func lanPageURL() -> URL? {
        ServerProfile.join(base: lanURL, path: "/")
    }

    func relayPageURL() -> URL? {
        ServerProfile.join(base: relayURL, path: "/")
    }

    func pageURL(for channel: Channel) -> URL? {
        switch channel {
        case .lan: return lanPageURL()
        case .relay: return relayPageURL()
        case .offline: return lanPageURL() ?? relayPageURL()
        }
    }

    var summary: String {
        let lan = ServerProfile.sanitizeBase(lanURL)
        let relay = ServerProfile.sanitizeBase(relayURL)
        return "LAN: " + lan + "  |  RELAY: " + relay
    }

    var isValid: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty && lanProbeURL() != nil
    }
}
