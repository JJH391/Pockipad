//
//  SkinSettingsView.swift
//  Pockipad
//
//  설정 > 배경 사진 화면. 내 사진을 터치패드 배경으로 깐다.
//  (예전엔 설정 첫 화면 맨 아래에 붙어 있던 skinSection을 옮긴 것.)
//

import PhotosUI
import SwiftUI

struct SkinSettingsView: View {

    /// 배경 사진 저장소. 상위 설정 화면에서 같은 것을 넘겨받는다.
    @ObservedObject var skin: SkinStore

    /// 배경 사진의 진하기
    @AppStorage("skinOpacity") private var skinOpacity = ButtonStyleSettings.defaultSkinOpacity

    /// 사진 앱에서 고른 항목이 잠깐 담기는 곳
    @State private var pickedItem: PhotosPickerItem?

    /// '사진 위치 맞추기' 화면이 열려 있는지
    @State private var showCrop = false

    var body: some View {
        Form {
            Section {
                // 사진 앱에서 고르기. PhotosPicker는 고른 사진만 넘겨주므로
                // '사진 전체 접근 권한'을 따로 요청할 필요가 없다.
                PhotosPicker(selection: $pickedItem, matching: .images) {
                    Label(skin.image == nil ? "사진 고르기" : "다른 사진으로 바꾸기",
                          systemImage: "photo")
                }

                if let image = skin.image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(height: 120)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .opacity(skinOpacity)
                        .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))

                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("사진 진하기")
                            Spacer()
                            Text(String(format: "%.0f%%", skinOpacity * 100))
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }

                        Slider(
                            value: $skinOpacity,
                            in: ButtonStyleSettings.skinOpacityRange,
                            step: ButtonStyleSettings.skinOpacityStep
                        )
                    }
                    .padding(.vertical, 4)

                    Button {
                        showCrop = true
                    } label: {
                        Label("사진 위치 맞추기", systemImage: "crop")
                    }

                    Button("사진 지우기", role: .destructive) {
                        skin.clear()
                    }
                }
            } header: {
                Text("배경 사진")
            } footer: {
                Text("터치패드 배경에 내 사진이 깔립니다. 너무 진하면 버튼이 잘 안 보이니 진하기로 맞춰보세요.")
            }
        }
        .navigationTitle("배경 사진")
        .navigationBarTitleDisplayMode(.inline)
        // 시트는 Section 안이 아니라 여기(맨 바깥)에 붙여야 한다.
        // Section 안에 붙이면 화면이 다시 그려질 때 시트가 저절로 닫힌다.
        .sheet(isPresented: $showCrop) {
            if let image = skin.image {
                SkinCropView(image: image)
            }
        }
        // 사진을 고르면 실제 이미지로 바꿔서 저장한다.
        .onChange(of: pickedItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    skin.save(image)
                }
                pickedItem = nil
            }
        }
    }
}
