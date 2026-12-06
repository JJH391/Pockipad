//
//  ContentView.swift
//  Pockipad
//
//  Phase 2: 연결되면 터치패드가 나타나고, 문지르면 맥 커서가 움직인다.
//

import SwiftUI
import UIKit   // 화면 자동잠금 끄기(UIApplication)를 위해

struct ContentView: View {

    /// 앱이 앞에 있는지/뒤로 갔는지 상태. 다시 앞으로 오면 재연결을 시도한다.
    @Environment(\.scenePhase) private var scenePhase

    /// `@StateObject` = 이 화면이 MouseClient를 소유하고, 화면이 살아있는 동안 유지한다.
    @StateObject private var client = MouseClient()

    /// 같은 Wi-Fi의 맥들을 자동으로 찾아주는 도구.
    @StateObject private var finder = MacFinder()

    /// 터치패드 배경에 깔 내 사진.
    @StateObject private var skin = SkinStore()

    /// 배경 사진의 진하기. 설정 화면과 같은 열쇠를 쓴다.
    @AppStorage("skinOpacity") private var skinOpacity = ButtonStyleSettings.defaultSkinOpacity

    /// 버튼 배경의 진하기. 설정 화면과 같은 열쇠를 쓴다.
    @AppStorage("buttonOpacity") private var buttonOpacity = ButtonStyleSettings.defaultButtonOpacity

    /// 배경 사진을 좌우/상하로 얼마나 밀었는지 (-0.5~0.5, 0=가운데).
    @AppStorage("skinFocusX") private var skinFocusX = 0.0
    @AppStorage("skinFocusY") private var skinFocusY = 0.0

    /// 배경 사진 확대 배율 (1.0 = 꽉 채운 기본 크기).
    @AppStorage("skinZoom") private var skinZoom = 1.0

    /// 입력한 IP 주소를 기억해둔다. 앱을 껐다 켜도 남아있다.
    @AppStorage("macHost") private var host = ""

    /// 드래그 잠금이 켜져 있는지
    @State private var isDragging = false

    /// 설정 화면이 열려 있는지
    @State private var showSettings = false

    /// 저장된 감도. 설정 화면과 같은 열쇠("sensitivity")를 쓰므로 값이 공유된다.
    @AppStorage("sensitivity") private var sensitivity = SensitivitySettings.defaultValue

    /// 저장된 버튼 색상. 설정 화면과 같은 열쇠를 쓰므로 값이 공유된다.
    @AppStorage("buttonColorHex") private var buttonColorHex = ButtonStyleSettings.defaultColorHex

    /// 색상 코드 문자열을 실제 색으로 바꿔서 버튼에 쓴다.
    private var buttonColor: Color { Color(hex: buttonColorHex) }

    /// 저장된 버튼 크기 배율.
    @AppStorage("buttonSizeScale") private var buttonSizeScale = ButtonStyleSettings.defaultSizeScale

    /// 저장된 버튼 모양.
    @AppStorage("buttonShape") private var buttonShapeRaw = ButtonStyleSettings.defaultShape.rawValue

    /// 저장된 문자열을 실제 모양으로 바꾼다. 값이 깨졌으면 기본 모양으로.
    private var buttonShape: ButtonShapeOption {
        ButtonShapeOption(rawValue: buttonShapeRaw) ?? ButtonStyleSettings.defaultShape
    }

    /// 버튼 배치를 저장한 문자열 (JSON)
    @AppStorage("controlLayout") private var controlLayoutRaw = ""

    /// 지금 화면에 쓰는 버튼 배치. 드래그 중에도 실시간으로 바뀌어야 해서 @State로 둔다.
    @State private var layout = ControlLayout.default

    /// 배치 편집 모드가 켜져 있는지. 켜지면 버튼이 동작 대신 '끌어 옮기기'가 된다.
    @State private var isEditingLayout = false

    /// 스크롤 버튼을 누르고 있는 동안 반복 실행하는 타이머.
    @State private var scrollTimer: Timer?

    /// 크기 조절을 시작한 순간의 배율. 조절 중 값이 튀지 않도록 기준점으로 쓴다.
    @State private var resizeAnchor: Double?

    var body: some View {
        VStack(spacing: 20) {
            header

            if isConnected {
                controlCanvas
            } else {
                setupPanel
                Spacer()
            }
        }
        .padding(20)
        // 연결이 끊기면 맥은 버튼을 자동으로 놓는다.
        // 아이폰 화면의 '잡는 중' 표시도 같이 풀어줘야 상태가 어긋나지 않는다.
        .onChange(of: isConnected) { _, nowConnected in
            // 마우스로 쓰는 동안 화면이 저절로 꺼지지 않게 한다 (연결됐을 때만).
            UIApplication.shared.isIdleTimerDisabled = nowConnected
            if !nowConnected {
                isDragging = false
                isEditingLayout = false   // 연결이 끊기면 편집 모드도 자동으로 끈다
            }
        }
        // 앱을 다시 열었을 때(백그라운드 갔다 복귀), 나도 모르게 끊겼으면 다시 연결한다.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { client.reconnectIfDropped() }
        }
        .onAppear {
            Haptics.prepare()
            client.sensitivity = sensitivity   // 저장돼 있던 값을 통신 쪽에 알려준다
            // 저장돼 있던 버튼 배치를 불러온다. 처음이면 기본 배치.
            layout = controlLayoutRaw.isEmpty ? .default : .decoded(from: controlLayoutRaw)
        }
        // 슬라이더를 움직이면 곧바로 반영된다. 설정 화면을 닫을 필요가 없다.
        .onChange(of: sensitivity) { _, newValue in
            client.sensitivity = newValue
        }
        // 설정 화면에서 프리셋을 적용하면 저장된 배치 문자열이 바뀐다.
        // 그때 화면에 쓰는 layout도 다시 읽어와야 즉시 반영된다.
        .onChange(of: controlLayoutRaw) { _, newValue in
            layout = newValue.isEmpty ? .default : .decoded(from: newValue)
        }
        .sheet(isPresented: $showSettings) {
            SettingsView(skin: skin)
        }
    }

    // MARK: - 화면 조각들

    private var header: some View {
        HStack {
            Text("Pockipad")
                .font(.title2.bold())

            Spacer()

            statusBadge

            if isConnected {
                // 배치 편집 모드 켜기/끄기. 켜져 있으면 체크(주황)로 바뀐다.
                Button {
                    isEditingLayout.toggle()
                    Haptics.tap()
                } label: {
                    Image(systemName: isEditingLayout ? "checkmark" : "pencil")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .tint(isEditingLayout ? .orange : .accentColor)

                Button("끊기") { client.disconnect() }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }

            Button {
                showSettings = true
            } label: {
                Image(systemName: "gearshape")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
    }

    // MARK: - 버튼 배치 캔버스

    /// 터치패드를 배경으로 깔고, 그 위에 버튼들을 저장된 위치대로 띄운다.
    /// 이렇게 하면 버튼을 화면 위쪽(터치패드 위)까지 자유롭게 옮길 수 있다.
    private var controlCanvas: some View {
        GeometryReader { geo in
            ZStack {
                // 배경: 손가락을 문지르는 터치패드. 화면 전체를 채운다.
                TrackpadView(
                    onMove: { dx, dy in client.sendMove(dx: dx, dy: dy) },
                    onTap: {
                        client.sendClick(.left)
                        Haptics.tap()
                    },
                    onDoubleTap: {
                        client.sendDoubleClick()
                        Haptics.firm()
                    }
                )
                .frame(width: geo.size.width, height: geo.size.height)
                // 내 사진을 터치패드 위에 겹쳐 깐다.
                // allowsHitTesting(false) = 사진은 손가락을 가로채지 않고 통과시킨다.
                // 이게 없으면 사진이 터치를 먹어서 커서가 안 움직인다.
                .overlay {
                    if let image = skin.image {
                        // Color.clear로 프레임 크기를 고정하고, 그 안에서 사진을 밀어
                        // '보일 부분'을 정한다. 자르기는 고정된 바깥 프레임에서 한다.
                        Color.clear
                            .overlay(
                                Image(uiImage: image)
                                    .resizable()
                                    .scaledToFill()
                                    .scaleEffect(skinZoom)   // 사용자가 정한 확대 배율
                                    .offset(skinFillOffset(
                                        imageSize: image.size,
                                        frameSize: geo.size,
                                        focusX: skinFocusX,
                                        focusY: skinFocusY,
                                        zoom: skinZoom
                                    ))
                            )
                            .frame(width: geo.size.width, height: geo.size.height)
                            .clipShape(RoundedRectangle(cornerRadius: 20))
                            .opacity(skinOpacity)
                            .allowsHitTesting(false)
                    }
                }

                // 그 위에 떠 있는 버튼들.
                ForEach(ControlButtonKind.allCases) { kind in
                    controlButton(kind, canvas: geo.size)
                        // 비율 좌표(0~1)를 실제 픽셀 위치로 바꿔서 그 자리에 놓는다.
                        .position(
                            x: layout.position(for: kind).x * geo.size.width,
                            y: layout.position(for: kind).y * geo.size.height
                        )
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            // 드래그 위치를 '캔버스 전체' 기준으로 재려고 이름을 붙여둔다.
            // 이게 없으면 손가락 위치가 '버튼 자기 자신' 기준으로 잡혀 버튼이 튄다.
            .coordinateSpace(.named("controlCanvas"))
        }
        .overlay(alignment: .top) {
            if isEditingLayout {
                HStack(spacing: 12) {
                    Text("끌어서 옮기고, 모서리로 크기 조절")
                    Divider().frame(height: 14)
                    Button("기본값으로") { resetLayout() }
                }
                .font(.caption)
                .padding(.horizontal, 14).padding(.vertical, 8)
                .background(.thinMaterial, in: Capsule())
            }
        }
    }

    /// 버튼 위치·크기를 처음 상태로 되돌린다.
    private func resetLayout() {
        layout = .default
        controlLayoutRaw = layout.encoded()
        Haptics.firm()
    }

    /// 버튼 하나. 상황에 따라 세 가지로 나뉜다.
    @ViewBuilder
    private func controlButton(_ kind: ControlButtonKind, canvas: CGSize) -> some View {
        if isEditingLayout {
            // 편집 모드: 눌러도 동작 안 하고, 몸통은 끌어서 옮기고, 모서리로 크기 조절.
            styledLabel(kind, editing: true)
                .gesture(dragGesture(kind, canvas: canvas))
                .overlay(alignment: .bottomTrailing) {
                    resizeHandle(kind)
                }
        } else if kind == .scrollUp || kind == .scrollDown {
            // 스크롤: 누르고 있는 동안 계속 스크롤 (실제 휠처럼).
            styledLabel(kind, editing: false)
                .contentShape(Rectangle())
                .gesture(scrollHoldGesture(kind))
        } else {
            // 나머지: 톡 누르면 동작.
            styledLabel(kind, editing: false)
                .contentShape(Rectangle())
                .onTapGesture { performAction(kind) }
        }
    }

    /// 버튼의 겉모습 (색·크기·모양을 직접 그린다).
    private func styledLabel(_ kind: ControlButtonKind, editing: Bool) -> some View {
        let size = buttonSize(for: kind)
        let color = tint(for: kind)
        let radius = min(buttonShape.cornerRadius, size.height / 2)

        return label(for: kind)
            // 배경이 진해지면(불투명도 높음) 글씨를 흰색으로 바꿔 잘 보이게 한다.
            .foregroundStyle(buttonOpacity > 0.55 ? Color.white : color)
            .frame(width: size.width, height: size.height)
            .background(color.opacity(buttonOpacity), in: RoundedRectangle(cornerRadius: radius))
            .overlay {
                RoundedRectangle(cornerRadius: radius)
                    .strokeBorder(color.opacity(0.35), lineWidth: 1)
            }
            .overlay {
                // 편집 중이면 점선 테두리를 덧대 '옮길 수 있다'를 알린다.
                if editing {
                    RoundedRectangle(cornerRadius: radius)
                        .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [5]))
                        .foregroundStyle(.secondary)
                }
            }
    }

    /// 버튼 안에 들어갈 글자/아이콘.
    @ViewBuilder
    private func label(for kind: ControlButtonKind) -> some View {
        switch kind {
        case .back:       Image(systemName: "chevron.left")
        case .forward:    Image(systemName: "chevron.right")
        case .scrollUp:   Image(systemName: "chevron.up")
        case .scrollDown: Image(systemName: "chevron.down")
        case .leftClick:  Text("좌클릭").font(.headline)
        case .rightClick: Text("우클릭").font(.headline)
        case .drag:
            VStack(spacing: 2) {
                Image(systemName: isDragging ? "hand.raised.fill" : "hand.raised")
                Text(isDragging ? "잡는 중" : "드래그").font(.caption2)
            }
        }
    }

    /// 톡 눌렀을 때 하는 일. (스크롤은 여기 안 옴 — 누르고 있는 방식이라 따로 처리)
    private func performAction(_ kind: ControlButtonKind) {
        switch kind {
        case .back:
            client.sendNavigate(.back); Haptics.tap()
        case .forward:
            client.sendNavigate(.forward); Haptics.tap()
        case .leftClick:
            client.sendClick(.left); Haptics.tap()
        case .rightClick:
            client.sendClick(.right); Haptics.tap()
        case .drag:
            isDragging.toggle()
            client.sendDrag(isDragging)
            Haptics.firm()   // 상태가 바뀌는 동작이라 묵직하게
        case .scrollUp, .scrollDown:
            break            // 스크롤은 scrollHoldGesture가 담당
        }
    }

    /// 버튼 색. 드래그는 '잡는 중'일 때만 주황, 뒤로/앞으로는 눈에 덜 띄는 회색.
    private func tint(for kind: ControlButtonKind) -> Color {
        switch kind {
        case .drag:                   return isDragging ? .orange : buttonColor
        case .back, .forward:         return .secondary
        case .leftClick, .rightClick, .scrollUp, .scrollDown: return buttonColor
        }
    }

    /// 버튼 크기. 전체 크기(buttonSizeScale) × 이 버튼만의 크기(layout.scale) 를 반영한다.
    private func buttonSize(for kind: ControlButtonKind) -> CGSize {
        let base: CGSize
        switch kind {
        case .back, .forward, .scrollUp, .scrollDown: base = CGSize(width: 60, height: 48)
        case .leftClick, .rightClick:                 base = CGSize(width: 96, height: 56)
        case .drag:                                   base = CGSize(width: 92, height: 56)
        }
        let factor = buttonSizeScale * layout.scale(for: kind)
        return CGSize(width: base.width * factor, height: base.height * factor)
    }

    /// 편집 모드에서 버튼 오른쪽아래에 뜨는 크기 조절 손잡이.
    private func resizeHandle(_ kind: ControlButtonKind) -> some View {
        Image(systemName: "arrow.up.left.and.arrow.down.right")
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(.white)
            .padding(6)
            .background(Circle().fill(.blue))
            .offset(x: 9, y: 9)   // 버튼 모서리에 살짝 걸치게
            // 몸통의 '옮기기' 제스처보다 우선하도록 highPriority로 둔다.
            .highPriorityGesture(resizeGesture(kind))
    }

    /// 손잡이를 끌어 이 버튼만의 크기를 바꾸는 제스처.
    private func resizeGesture(_ kind: ControlButtonKind) -> some Gesture {
        DragGesture()
            .onChanged { value in
                // 조절 시작 시점의 배율을 기준점으로 잡는다 (안 그러면 값이 튄다).
                let start = resizeAnchor ?? layout.scale(for: kind)
                if resizeAnchor == nil { resizeAnchor = start }

                // 오른쪽아래로 끌면 커지고, 왼쪽위로 끌면 작아진다. 0.6~2.2배로 제한.
                let delta = (value.translation.width + value.translation.height) / 200
                layout.scales[kind.rawValue] = min(max(start + delta, 0.6), 2.2)
            }
            .onEnded { _ in
                resizeAnchor = nil
                controlLayoutRaw = layout.encoded()   // 손을 떼면 저장
                Haptics.tap()
            }
    }

    /// 편집 모드에서 버튼을 끌어 옮기는 제스처.
    private func dragGesture(_ kind: ControlButtonKind, canvas: CGSize) -> some Gesture {
        DragGesture(coordinateSpace: .named("controlCanvas"))
            .onChanged { value in
                // 손가락 위치를 다시 비율(0~1)로 바꿔 저장. 가장자리로 벗어나지 않게 살짝 가둔다.
                layout.positions[kind.rawValue] = CGPoint(
                    x: clampNormalized(value.location.x / canvas.width),
                    y: clampNormalized(value.location.y / canvas.height)
                )
            }
            .onEnded { _ in
                controlLayoutRaw = layout.encoded()   // 손을 떼면 저장
                Haptics.tap()
            }
    }

    /// 스크롤 버튼을 누르고 있는 동안 반복 실행하는 제스처.
    private func scrollHoldGesture(_ kind: ControlButtonKind) -> some Gesture {
        let amount: Double = (kind == .scrollUp) ? 24 : -24
        return DragGesture(minimumDistance: 0)
            .onChanged { _ in startScroll(amount) }
            .onEnded { _ in stopScroll() }
    }

    private func startScroll(_ amount: Double) {
        guard scrollTimer == nil else { return }   // 이미 누르는 중이면 중복 방지
        client.sendScroll(amount)                   // 누르자마자 한 번
        scrollTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { _ in
            client.sendScroll(amount)
        }
    }

    private func stopScroll() {
        scrollTimer?.invalidate()
        scrollTimer = nil
    }

    /// 0~1 범위를 살짝 안쪽(0.08~0.92)으로 가둬서 버튼이 화면 밖으로 안 나가게 한다.
    private func clampNormalized(_ value: CGFloat) -> CGFloat {
        min(max(value, 0.08), 0.92)
    }

    /// 연결 전에만 보이는 설정 영역
    private var setupPanel: some View {
        VStack(spacing: 24) {
            foundMacsSection
            manualHostSection

            Text("맥 터미널에서 서버를 먼저 실행하세요.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.top, 20)
        // 이 화면(연결 전)이 보이는 동안만 맥을 찾는다.
        .onAppear { finder.start() }
        .onDisappear { finder.stop() }
    }

    /// 자동으로 찾은 맥 목록.
    private var foundMacsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "wifi")
                Text("찾은 맥")
                    .font(.headline)
                Spacer()
                if finder.macs.isEmpty {
                    ProgressView()   // 아직 못 찾았으면 도는 표시
                }
            }

            if finder.macs.isEmpty {
                Text("같은 Wi-Fi에서 서버를 켠 맥을 찾는 중…")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(finder.macs) { mac in
                    Button {
                        connect(to: mac)
                    } label: {
                        HStack {
                            Image(systemName: "desktopcomputer")
                            Text(mac.name)
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 12).padding(.horizontal, 14)
                        .background(Color.gray.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    /// 자동 검색이 안 될 때를 위한 IP 직접 입력.
    private var manualHostSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("또는 IP 직접 입력")
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack(spacing: 8) {
                TextField("192.168.0.1", text: $host)
                    .textFieldStyle(.roundedBorder)
                    .keyboardType(.decimalPad)
                    .autocorrectionDisabled()

                Button("연결") { client.connect(host: host) }
                    .buttonStyle(.borderedProminent)
            }
        }
    }

    /// 찾은 맥의 IP를 알아낸 뒤 연결한다.
    private func connect(to mac: DiscoveredMac) {
        finder.resolve(mac) { resolvedHost in
            if let resolvedHost {
                host = resolvedHost          // 다음을 위해 저장도 해둔다
                client.connect(host: resolvedHost)
            } else {
                client.connect(host: host)   // 못 알아내면 마지막 IP로라도 시도
            }
        }
    }

    /// 현재 연결 상태를 색깔 점 + 글자로 보여준다.
    private var statusBadge: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(statusColor)
                .frame(width: 10, height: 10)

            Text(statusText)
                .font(.caption)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(statusColor.opacity(0.12), in: Capsule())
    }

    // MARK: - 상태에 따라 달라지는 값들

    private var isConnected: Bool {
        if case .connected = client.state { return true }
        return false
    }

    private var statusColor: Color {
        switch client.state {
        case .disconnected: return .gray
        case .connecting:   return .orange
        case .connected:    return .green
        case .failed:       return .red
        }
    }

    private var statusText: String {
        switch client.state {
        case .disconnected:      return "연결 안 됨"
        case .connecting:        return "연결하는 중…"
        case .connected:         return "연결됨"
        case .failed(let why):   return "실패: \(why)"
        }
    }
}

#Preview {
    ContentView()
}
