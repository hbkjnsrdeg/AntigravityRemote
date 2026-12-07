import Foundation

struct ProbeResult {
    let reachable: Bool
    let statusCode: Int?
    let rttMs: Int?
    let message: String
}

final class ProbeTrustDelegate: NSObject, URLSessionDelegate {
    private let lock = NSLock()
    private var allow = true

    func setAllowSelfSigned(_ value: Bool) {
        lock.lock()
        allow = value
        lock.unlock()
    }

    private var isAllowed: Bool {
        lock.lock()
        defer { lock.unlock() }
        return allow
    }

    func urlSession(_ session: URLSession,
                    didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        if challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
           isAllowed,
           let trust = challenge.protectionSpace.serverTrust {
            completionHandler(.useCredential, URLCredential(trust: trust))
            return
        }
        completionHandler(.performDefaultHandling, nil)
    }
}

final class ProbeService {
    static let shared = ProbeService()

    private let session: URLSession
    private let trustDelegate: ProbeTrustDelegate

    private init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 2.0
        configuration.timeoutIntervalForResource = 3.0
        configuration.waitsForConnectivity = false
        configuration.httpMaximumConnectionsPerHost = 2
        configuration.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        configuration.urlCache = nil
        configuration.allowsCellularAccess = true

        let delegate = ProbeTrustDelegate()
        self.trustDelegate = delegate
        self.session = URLSession(configuration: configuration, delegate: delegate, delegateQueue: nil)
    }

    func probe(url: URL,
               trustSelfSigned: Bool,
               timeout: TimeInterval = 2.0,
               completion: @escaping (ProbeResult) -> Void) {
        trustDelegate.setAllowSelfSigned(trustSelfSigned)

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = timeout
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        request.setValue("AntigravityRemote/1.0 (iOS)", forHTTPHeaderField: "User-Agent")

        let started = CFAbsoluteTimeGetCurrent()

        let task = session.dataTask(with: request) { _, response, error in
            let elapsed = CFAbsoluteTimeGetCurrent() - started
            let rtt = Int((elapsed * 1000.0).rounded())

            if let http = response as? HTTPURLResponse {
                let code = http.statusCode
                let ok = code >= 100 && code < 500
                let message = ok ? "HTTP " + String(code) : "HTTP " + String(code)
                DispatchQueue.main.async {
                    completion(ProbeResult(reachable: ok, statusCode: code, rttMs: rtt, message: message))
                }
                return
            }

            if let error = error as NSError? {
                if error.code == NSURLErrorCancelled {
                    DispatchQueue.main.async {
                        completion(ProbeResult(reachable: false, statusCode: nil, rttMs: nil, message: "已取消"))
                    }
                    return
                }
                DispatchQueue.main.async {
                    completion(ProbeResult(reachable: false,
                                           statusCode: nil,
                                           rttMs: nil,
                                           message: error.localizedDescription))
                }
                return
            }

            DispatchQueue.main.async {
                completion(ProbeResult(reachable: false, statusCode: nil, rttMs: nil, message: "无响应"))
            }
        }
        task.resume()
    }
}
