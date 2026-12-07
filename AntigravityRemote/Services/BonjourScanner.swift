import Foundation
import Darwin

final class BonjourScanner: NSObject, ObservableObject {
    static let serviceTypes: [String] = ["_antigravity._tcp.", "_http._tcp.", "_https._tcp."]

    @Published private(set) var services: [DiscoveredService] = []
    @Published private(set) var isScanning: Bool = false
    @Published private(set) var statusText: String = "尚未扫描"

    private var browsers: [NetServiceBrowser] = []
    private var resolvers: [NetService] = []
    private var seenKeys: Set<String> = []

    func start() {
        stop()
        services = []
        seenKeys = []
        isScanning = true
        statusText = "正在扫描局域网服务"

        for type in BonjourScanner.serviceTypes {
            let browser = NetServiceBrowser()
            browser.delegate = self
            browsers.append(browser)
            browser.searchForServices(ofType: type, inDomain: "local.")
        }
    }

    func stop() {
        for browser in browsers {
            browser.stop()
        }
        browsers.removeAll()

        for service in resolvers {
            service.stop()
        }
        resolvers.removeAll()

        isScanning = false
        statusText = services.isEmpty ? "未发现服务" : "已发现 " + String(services.count) + " 个服务"
    }

    func clear() {
        stop()
        services = []
        seenKeys = []
        statusText = "尚未扫描"
    }

    private func removeService(named name: String, type: String) {
        services.removeAll { $0.name == name && $0.type == type }
        statusText = services.isEmpty ? "未发现服务" : "已发现 " + String(services.count) + " 个服务"
    }

    private static func bestHost(from service: NetService) -> String? {
        guard let addresses = service.addresses, !addresses.isEmpty else {
            return service.hostName
        }

        var ipv4: String?
        var ipv6: String?

        for data in addresses {
            let candidate: String? = data.withUnsafeBytes { raw -> String? in
                guard let base = raw.baseAddress else { return nil }
                let family = Int32(base.assumingMemoryBound(to: sockaddr.self).pointee.sa_family)

                if family == AF_INET {
                    var addr = base.assumingMemoryBound(to: sockaddr_in.self).pointee.sin_addr
                    var buffer = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
                    let result = buffer.withUnsafeMutableBufferPointer { pointer -> UnsafePointer<CChar>? in
                        inet_ntop(AF_INET, &addr, pointer.baseAddress, socklen_t(INET_ADDRSTRLEN))
                    }
                    if result != nil {
                        return String(cString: buffer)
                    }
                    return nil
                }

                if family == AF_INET6 {
                    var addr = base.assumingMemoryBound(to: sockaddr_in6.self).pointee.sin6_addr
                    var buffer = [CChar](repeating: 0, count: Int(INET6_ADDRSTRLEN))
                    let result = buffer.withUnsafeMutableBufferPointer { pointer -> UnsafePointer<CChar>? in
                        inet_ntop(AF_INET6, &addr, pointer.baseAddress, socklen_t(INET6_ADDRSTRLEN))
                    }
                    if let pointer = result, let text = String(validatingUTF8: pointer) {
                        if text.lowercased().hasPrefix("fe80") { return nil }
                        return text
                    }
                    return nil
                }

                return nil
            }

            guard let text = candidate, !text.isEmpty else { continue }
            if text.contains(":") {
                if ipv6 == nil { ipv6 = text }
            } else {
                if ipv4 == nil { ipv4 = text }
            }
        }

        return ipv4 ?? ipv6 ?? service.hostName
    }
}

extension BonjourScanner: NetServiceBrowserDelegate {
    func netServiceBrowser(_ browser: NetServiceBrowser, didFind service: NetService, moreComing: Bool) {
        service.delegate = self
        resolvers.append(service)
        statusText = "正在解析服务地址"
        service.resolve(withTimeout: 5.0)
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didRemove service: NetService, moreComing: Bool) {
        removeService(named: service.name, type: service.type)
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didNotSearch errorDict: [String: NSNumber]) {
        statusText = "扫描失败：\(errorDict)"
    }
}

extension BonjourScanner: NetServiceDelegate {
    func netServiceDidResolveAddress(_ sender: NetService) {
        guard sender.port > 0 else { return }
        guard let host = BonjourScanner.bestHost(from: sender) else { return }

        var txt: [String: String] = [:]
        if let data = sender.txtRecordData() {
            let dictionary = NetService.dictionary(fromTXTRecord: data)
            for (key, value) in dictionary {
                if let text = String(data: value, encoding: .utf8) {
                    txt[key] = text
                }
            }
        }

        let key = sender.name + "|" + host + "|" + String(sender.port)
        guard !seenKeys.contains(key) else { return }
        seenKeys.insert(key)

        let discovered = DiscoveredService(id: key,
                                           name: sender.name,
                                           type: sender.type,
                                           host: host,
                                           port: sender.port,
                                           txt: txt)
        services.append(discovered)
        services.sort { lhs, rhs in
            if lhs.isAntigravity != rhs.isAntigravity {
                return lhs.isAntigravity
            }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
        statusText = "已发现 " + String(services.count) + " 个服务"
    }

    func netService(_ sender: NetService, didNotResolve errorDict: [String: NSNumber]) {
        statusText = "解析失败：" + sender.name
    }
}
