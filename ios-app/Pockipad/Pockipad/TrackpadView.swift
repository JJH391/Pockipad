//
//  TrackpadView.swift
//  Pockipad
//
//  손가락 움직임을 읽는 영역.
//  이 뷰는 '통신'을 전혀 모른다. 움직인 양을 바깥으로 알려주기만 한다.
//

import SwiftUI

struct TrackpadView: View {

    /// 손가락이 움직일 때마다 '직전보다 얼마나 움직였는지'를 바깥에 전달한다.
    let onMove: (CGFloat, CGFloat) -> Void

    /// 톡 한 번 두드렸을 때 (= 좌클릭)
    let onTap: () -> Void

    /// 연속으로 두 번 두드렸을 때 (= 더블클릭)
    let onDoubleTap: () -> Void

    /// 직전 탭이 언제였는지. 두 번 연속 탭인지 판단하는 데 쓴다.
    @State private var lastTapDate: Date?

    /// 직전 프레임의 누적 이동량을 기억해둔다.
    ///
    /// DragGesture가 주는 `translation`은 '손가락을 처음 댄 곳에서부터의 누적값'이다.
    /// 우리가 필요한 건 '직전보다 추가로 움직인 양'이므로 빼서 써야 한다.
    /// 이걸 안 하면 커서가 점점 가속하며 날아가버린다.
    @State private var lastTranslation: CGSize = .zero

    var body: some View {
        RoundedRectangle(cornerRadius: 20)
            .fill(Color.gray.opacity(0.15))
            .overlay(
                RoundedRectangle(cornerRadius: 20)
                    .strokeBorder(Color.gray.opacity(0.3), lineWidth: 1)
            )
            .overlay(
                VStack(spacing: 6) {
                    Image(systemName: "hand.draw")
                        .font(.system(size: 32))
                    Text("여기를 문지르세요")
                        .font(.callout)
                }
                .foregroundStyle(.secondary)
                // 안내 문구가 터치를 가로채지 않도록 통과시킨다.
                .allowsHitTesting(false)
            )
            .gesture(
                // minimumDistance: 0 → 손가락을 대자마자 바로 반응한다.
                // 기본값(10)이면 살짝 움직였을 때 반응이 없어 답답하게 느껴진다.
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let dx = value.translation.width - lastTranslation.width
                        let dy = value.translation.height - lastTranslation.height
                        lastTranslation = value.translation
                        onMove(dx, dy)
                    }
                    .onEnded { value in
                        // 손가락을 떼면 기준점을 초기화한다.
                        // 안 하면 다음에 손을 댔을 때 커서가 순간이동한다.
                        lastTranslation = .zero

                        handleLift(totalTranslation: value.translation)
                    }
            )
    }

    /// 손가락을 뗀 순간, 방금 동작이 '탭'이었는지 '커서 이동'이었는지 판단한다.
    ///
    /// TapGesture를 따로 붙이면 DragGesture와 서로 자기가 처리하겠다고 싸운다.
    /// 대신 드래그가 끝났을 때 "거의 안 움직였으면 탭이었다"고 보면 충돌이 없다.
    private func handleLift(totalTranslation: CGSize) {
        let distance = hypot(totalTranslation.width, totalTranslation.height)

        // 사람이 '가만히' 두드려도 손가락은 몇 픽셀씩 흔들린다. 그 정도는 봐준다.
        guard distance < 10 else {
            lastTapDate = nil   // 커서를 움직였으면 탭 연속성은 끊긴다
            return
        }

        let now = Date()

        // 직전 탭으로부터 0.3초 안에 또 탭했으면 더블클릭으로 본다.
        if let last = lastTapDate, now.timeIntervalSince(last) < 0.3 {
            lastTapDate = nil   // 세 번째 탭이 또 더블클릭이 되지 않도록 초기화
            onDoubleTap()
        } else {
            lastTapDate = now
            onTap()
        }
    }
}
