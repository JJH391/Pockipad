//
//  MouseClient.swift
//  Pockipad
//
//  맥 서버와의 통신만 담당한다. 화면(UI)은 전혀 모른다.
//  이렇게 나눠두면 나중에 기능이 늘어나도 코드가 꼬이지 않는다.
//

import Combine   // ObservableObject / @Published 가 들어있는 곳
import Foundation

/// 클릭할 버튼 종류. rawValue가 그대로 통신 메시지("C:left")에 쓰인다.
enum MouseButton: String {
    case left
    case right
}

/// 뒤로가기/앞으로가기 방향. rawValue가 그대로 통신 메시지("N:back")에 쓰인다.
enum NavigateDirection: String {
    case back
    case forward
}

/// 지금 맥과 어떤 상태인지
enum ConnectionState {
    case disconnected       // 연결 안 됨
    case connecting         // 연결 시도 중
    case connected          // 연결 완료 (서버 인사까지 받음)
    case failed(String)     // 실패 — 이유를 담는다
}

/// `ObservableObject` = 이 값이 바뀌면 화면이 저절로 다시 그려진다.
@MainActor
final class MouseClient: ObservableObject {

    /// `@Published` 가 붙은 값이 바뀌면 SwiftUI가 알아서 화면을 갱신한다.
    @Published var state: ConnectionState = .disconnected

    /// 실제 통신 통로. iOS에 기본 내장이라 라이브러리 설치가 필요 없다.
    private var socket: URLSessionWebSocketTask?

    /// 마지막으로 연결한 맥 주소. 자동 재연결 때 여기로 다시 붙는다.
    private var lastHost: String?

    /// 사용자가 '끊기'를 직접 눌렀는지. true면 자동 재연결을 하지 않는다.
    private var isManualDisconnect = false

    /// 자동 재연결을 연달아 몇 번 실패했는지. 성공하면 0으로 되돌린다.
    private var reconnectAttempts = 0

    /// 이만큼 연달아 실패하면 자동 재연결을 포기한다 (약 1분).
    private let maxReconnectAttempts = 12

    /// 예약해둔 재연결 작업. 새 시도 전에 취소해 중복을 막는다.
    private var reconnectTask: Task<Void, Never>?

    /// 연결 세대 번호. 소켓을 새로 열 때마다 1 올린다.
    /// 예전 소켓에서 뒤늦게 오는 응답을 무시해, 재연결이 자기 발등 찍는 걸 막는다.
    private var generation = 0

    /// 맥 서버에 연결한다. (사용자가 직접 누르는 첫 연결)
    /// - Parameter host: 맥 터미널에 표시된 IP 주소 (예: "192.168.0.10")
    func connect(host: String) {
        let trimmed = host.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else {
            state = .failed("주소 형식이 올바르지 않습니다")
            return
        }
        isManualDisconnect = false
        reconnectAttempts = 0
        lastHost = trimmed
        openSocket(host: trimmed)
    }

    /// 실제로 소켓을 열어 연결을 시도한다. 첫 연결과 자동 재연결이 함께 쓴다.
    private func openSocket(host: String) {
        reconnectTask?.cancel()
        generation += 1                 // 이전 소켓의 뒤늦은 응답을 무효화
        socket?.cancel(with: .goingAway, reason: nil)

        guard let url = URL(string: "ws://\(host):8765") else {
            state = .failed("주소 형식이 올바르지 않습니다")
            return
        }

        state = .connecting
        socket = URLSession.shared.webSocketTask(with: url)
        socket?.resume()   // 여기서 실제로 연결 시도가 시작된다
        print("🔌 openSocket → ws://\(host):8765  (gen \(generation), attempt \(reconnectAttempts))")

        listen(generation: generation)
    }

    /// 연결을 끊는다. (사용자가 '끊기'를 누른 경우 — 자동 재연결도 함께 멈춘다)
    func disconnect() {
        isManualDisconnect = true
        reconnectTask?.cancel()
        reconnectTask = nil
        generation += 1
        socket?.cancel(with: .goingAway, reason: nil)
        socket = nil
        state = .disconnected
    }

    /// 앱이 다시 앞으로 돌아왔을 때, 나도 모르게 끊겨 있었으면 곧바로 다시 연결한다.
    func reconnectIfDropped() {
        guard let host = lastHost, !isManualDisconnect else { return }
        switch state {
        case .connected, .connecting:
            return   // 이미 잘 돼 있거나 시도 중이면 그대로 둔다
        default:
            reconnectAttempts = 0
            openSocket(host: host)
        }
    }

    /// 예기치 않게 끊겼을 때, 잠시 뒤 스스로 다시 연결을 시도한다.
    private func scheduleReconnect() {
        guard let host = lastHost, !isManualDisconnect else {
            print("🔌 재연결 안 함 (lastHost=\(lastHost ?? "nil"), 수동끊기=\(isManualDisconnect))")
            state = .disconnected
            return
        }
        guard reconnectAttempts < maxReconnectAttempts else {
            print("🔌 재연결 포기 (시도 \(reconnectAttempts)회 초과)")
            state = .failed("연결이 자꾸 끊깁니다. 다시 연결해 주세요.")
            return
        }
        print("🔌 \(min(Double(reconnectAttempts + 1), 5.0))초 뒤 재연결 예약 (다음 시도 \(reconnectAttempts + 1))")
        reconnectAttempts += 1
        state = .connecting   // 화면엔 '연결하는 중…'으로 보인다

        // 실패가 쌓일수록 간격을 넓혀 최대 5초까지. 와이파이·서버가 회복할 시간을 준다.
        let delay = min(Double(reconnectAttempts), 5.0)
        reconnectTask?.cancel()
        reconnectTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard let self, !Task.isCancelled, !self.isManualDisconnect else { return }
            self.openSocket(host: host)
        }
    }

    /// 커서를 움직이라고 맥에 알린다.
    ///
    /// - Parameters:
    ///   - dx: 손가락이 가로로 움직인 양 (오른쪽이 +)
    ///   - dy: 손가락이 세로로 움직인 양 (아래쪽이 +)
    ///
    /// iOS와 macOS 둘 다 '아래쪽이 +y'라서 위아래를 뒤집을 필요가 없다.
    func sendMove(dx: CGFloat, dy: CGFloat) {
        let moveX = Double(dx) * sensitivity
        let moveY = Double(dy) * sensitivity

        // 손가락을 댄 채 가만히 있어도 이벤트는 계속 날아온다.
        // 움직임이 없을 땐 보내지 않아서 불필요한 통신을 줄인다.
        guard abs(moveX) > 0.01 || abs(moveY) > 0.01 else { return }

        // 소수점 2자리까지만. 짧을수록 빠르다.
        send(String(format: "M:%.2f,%.2f", moveX, moveY))
    }

    /// 손가락 이동량을 몇 배로 부풀릴지. 설정 화면의 슬라이더가 이 값을 바꾼다.
    ///
    /// 저장은 화면 쪽(`@AppStorage`)이 맡고, 여기는 계산에 쓸 현재 값만 들고 있다.
    /// 통신 담당이 '저장'까지 알 필요는 없기 때문.
    var sensitivity: Double = SensitivitySettings.defaultValue

    /// 클릭했다고 맥에 알린다.
    func sendClick(_ button: MouseButton) {
        send("C:\(button.rawValue)")
    }

    /// 스크롤하라고 맥에 알린다. amount가 양수면 위로, 음수면 아래로.
    func sendScroll(_ amount: Double) {
        send(String(format: "S:%.0f", amount))
    }

    /// 뒤로가기/앞으로가기를 맥에 알린다.
    func sendNavigate(_ direction: NavigateDirection) {
        send("N:\(direction.rawValue)")
    }

    /// 더블클릭을 맥에 알린다.
    func sendDoubleClick() {
        send("C:double")
    }

    /// 드래그(왼쪽 버튼을 누른 채 유지)를 켜거나 끈다.
    func sendDrag(_ active: Bool) {
        send("D:\(active ? "on" : "off")")
    }

    /// 맥으로 메시지를 보낸다.
    func send(_ text: String) {
        socket?.send(.string(text)) { error in
            if let error {
                print("전송 실패: \(error.localizedDescription)")
            }
        }
    }

    /// 맥이 보내는 메시지를 계속 기다린다.
    ///
    /// 중요: `receive` 는 메시지를 **딱 한 개만** 받고 끝난다.
    /// 그래서 받을 때마다 자기 자신을 다시 불러서 계속 듣는 구조로 만든다.
    private func listen(generation gen: Int) {
        socket?.receive { [weak self] result in
            // 통신 응답은 백그라운드에서 오므로, 화면 관련 값은 메인으로 옮겨서 바꾼다.
            Task { @MainActor [weak self] in
                // 이미 다른 소켓으로 갈아탄 뒤라면(세대 불일치) 이 응답은 무시한다.
                guard let self, self.generation == gen else { return }

                switch result {
                case .success(let message):
                    if case .string(let text) = message, text == "WELCOME" {
                        // 맥이 인사를 보냈다 = 왕복 통신 성공!
                        self.state = .connected
                        self.reconnectAttempts = 0   // 성공했으니 실패 횟수 초기화
                        print("🔌 WELCOME 받음 → 연결됨 (gen \(gen))")
                    }
                    self.listen(generation: gen)   // 다음 메시지도 계속 듣기

                case .failure(let error):
                    // 예기치 않게 끊김 → 사용자가 끊은 게 아니면 스스로 다시 연결.
                    print("🔌 끊김 감지 (gen \(gen)): \(error.localizedDescription)")
                    self.socket = nil
                    self.scheduleReconnect()
                }
            }
        }
    }
}
