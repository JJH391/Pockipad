//
//  MacFinder.swift
//  Pockipad
//
//  같은 Wi-Fi에서 Bonjour로 광고 중인 맥 서버들을 찾는다.
//  '찾기'만 담당하고, 실제 연결(WebSocket)은 MouseClient가 한다.
//
//  ※ 주소를 알아낼 때 NetService를 쓴다. 이 API는 해결된 IP 주소를 명시적으로
//     addresses 배열로 돌려줘서, IP를 확실하게 얻을 수 있다.
//

import Combine   // ObservableObject / @Published 가 들어있는 곳
import Foundation

/// 검색된 맥 하나.
struct DiscoveredMac: Identifiable {
    let id: String          // 서비스 이름 (목록에서 겹치지 않는 열쇠)
    let name: String        // 화면에 보일 이름
    let service: NetService // 연결할 때 IP를 알아내는 데 쓴다
}

final class MacFinder: NSObject, ObservableObject {

    /// 지금까지 찾은 맥들. 바뀌면 화면이 저절로 갱신된다.
    @Published var macs: [DiscoveredMac] = []

    private let browser = NetServiceBrowser()

    /// 찾은 서비스들을 강하게 붙잡아 둔다. (안 그러면 사라져서 해결이 안 된다)
    private var found: [NetService] = []

    /// 지금 IP를 알아내는 중인 서비스와, 끝나면 부를 함수.
    private var resolving: NetService?
    private var onResolved: ((String?) -> Void)?

    override init() {
        super.init()
        browser.delegate = self
    }

    /// 맥 검색을 시작한다.
    func start() {
        // 맥 서버가 광고하는 것과 똑같은 이름표(_pockipad._tcp)를 찾는다.
        browser.searchForServices(ofType: "_pockipad._tcp.", inDomain: "local.")
    }

    /// 검색을 멈춘다.
    func stop() {
        browser.stop()
        found.removeAll()
        macs = []
    }

    /// 고른 맥의 실제 IP 주소를 알아낸다.
    /// - Parameter completion: 알아낸 IPv4 문자열 (실패하면 nil)
    func resolve(_ mac: DiscoveredMac, completion: @escaping (String?) -> Void) {
        resolving = mac.service
        onResolved = completion
        mac.service.delegate = self
        mac.service.resolve(withTimeout: 5)
    }

    /// NetService가 넘겨준 주소 목록에서 IPv4 하나를 문자열로 뽑는다.
    private func ipv4Address(from service: NetService) -> String? {
        guard let addresses = service.addresses else { return nil }

        for data in addresses {
            let host: String? = data.withUnsafeBytes { raw in
                guard let base = raw.baseAddress else { return nil }
                let sa = base.assumingMemoryBound(to: sockaddr.self)

                // IPv4 주소만 고른다 (AF_INET).
                guard sa.pointee.sa_family == sa_family_t(AF_INET) else { return nil }

                var addr = base.assumingMemoryBound(to: sockaddr_in.self).pointee.sin_addr
                var buffer = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
                inet_ntop(AF_INET, &addr, &buffer, socklen_t(INET_ADDRSTRLEN))
                return String(cString: buffer)
            }
            if let host { return host }
        }
        return nil
    }
}

// MARK: - 서비스 목록이 바뀔 때

extension MacFinder: NetServiceBrowserDelegate {
    func netServiceBrowser(_ browser: NetServiceBrowser, didFind service: NetService, moreComing: Bool) {
        if !found.contains(service) {
            found.append(service)
        }
        rebuildList()
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didRemove service: NetService, moreComing: Bool) {
        found.removeAll { $0 == service }
        rebuildList()
    }

    private func rebuildList() {
        macs = found.map { DiscoveredMac(id: $0.name, name: $0.name, service: $0) }
    }
}

// MARK: - IP 주소 해결 결과

extension MacFinder: NetServiceDelegate {
    func netServiceDidResolveAddress(_ sender: NetService) {
        let host = ipv4Address(from: sender)
        onResolved?(host)
        onResolved = nil
    }

    func netService(_ sender: NetService, didNotResolve errorDict: [String: NSNumber]) {
        onResolved?(nil)
        onResolved = nil
    }
}
