//
//  SkinCropView.swift
//  Pockipad
//
//  배경 사진에서 '보일 부분'을 손가락으로 끌어서 맞추는 화면.
//  실제 터치패드 배경과 똑같은 방식(꽉 채우기 + 밀기)으로 보여줘서
//  여기서 맞춘 그대로 배경에 반영된다.
//

import SwiftUI

struct SkinCropView: View {

    let image: UIImage

    // 메인 화면과 같은 열쇠를 써서 값이 공유된다.
    @AppStorage("skinFocusX") private var focusX = 0.0
    @AppStorage("skinFocusY") private var focusY = 0.0
    @AppStorage("skinZoom") private var zoom = 1.0

    @Environment(\.dismiss) private var dismiss

    // 제스처 시작 시점의 값들. 끄는/확대하는 동안 값이 튀지 않게 기준점으로 쓴다.
    @State private var startFocusX = 0.0
    @State private var startFocusY = 0.0
    @State private var startZoom = 1.0

    var body: some View {
        NavigationStack {
            GeometryReader { geo in
                let frameSize = geo.size

                Color.clear
                    .overlay(
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .scaleEffect(zoom)
                            .offset(skinFillOffset(
                                imageSize: image.size,
                                frameSize: frameSize,
                                focusX: focusX,
                                focusY: focusY,
                                zoom: zoom
                            ))
                    )
                    .frame(width: frameSize.width, height: frameSize.height)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .contentShape(Rectangle())
                    .gesture(dragGesture(frameSize: frameSize))
                    .simultaneousGesture(zoomGesture)
                    .overlay(alignment: .top) {
                        Text("끌어서 이동 · 손가락 두 개로 확대/축소")
                            .font(.caption)
                            .padding(.horizontal, 12).padding(.vertical, 6)
                            .background(.thinMaterial, in: Capsule())
                            .padding(.top, 8)
                    }
            }
            .padding()
            .navigationTitle("사진 위치")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("초기화") {
                        focusX = 0
                        focusY = 0
                        zoom = 1
                        startFocusX = 0
                        startFocusY = 0
                        startZoom = 1
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("완료") { dismiss() }
                }
            }
        }
        .onAppear {
            startFocusX = focusX
            startFocusY = focusY
            startZoom = zoom
        }
    }

    private func dragGesture(frameSize: CGSize) -> some Gesture {
        DragGesture()
            .onChanged { value in
                // 사진이 프레임 밖으로 넘치는 양(확대 반영). 이 안에서만 움직일 수 있다.
                let overflow = skinFillOverflow(imageSize: image.size, frameSize: frameSize, zoom: zoom)

                // 손가락이 움직인 픽셀을 비율로 바꿔 더한다. 사진이 손가락을 따라간다.
                if overflow.width > 0 {
                    focusX = clampFocus(startFocusX + Double(value.translation.width) / overflow.width)
                }
                if overflow.height > 0 {
                    focusY = clampFocus(startFocusY + Double(value.translation.height) / overflow.height)
                }
            }
            .onEnded { _ in
                startFocusX = focusX
                startFocusY = focusY
            }
    }

    private var zoomGesture: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                // 1.0~4.0배로 제한. 1.0 밑으로 내려가면 사진에 빈 곳이 생긴다.
                zoom = min(max(startZoom * value.magnification, 1.0), 4.0)
            }
            .onEnded { _ in
                startZoom = zoom
            }
    }

    /// -0.5 ~ 0.5 범위로 가둔다. 이 범위를 넘으면 사진에 빈 곳이 보인다.
    private func clampFocus(_ value: Double) -> Double {
        min(max(value, -0.5), 0.5)
    }
}
