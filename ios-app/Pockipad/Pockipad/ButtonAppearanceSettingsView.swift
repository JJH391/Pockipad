//
//  ButtonAppearanceSettingsView.swift
//  Pockipad
//
//  설정 > 버튼 꾸미기 화면. 버튼의 색·크기·모양·진하기를 여기서 다룬다.
//  (예전엔 이 항목들이 설정 첫 화면에 다 펼쳐져 있어 복잡했다. 카테고리로 접었다.)
//

import SwiftUI

struct ButtonAppearanceSettingsView: View {

    @AppStorage("buttonColorHex") private var buttonColorHex = ButtonStyleSettings.defaultColorHex
    @AppStorage("buttonSizeScale") private var buttonSizeScale = ButtonStyleSettings.defaultSizeScale
    @AppStorage("buttonShape") private var buttonShapeRaw = ButtonStyleSettings.defaultShape.rawValue
    @AppStorage("buttonOpacity") private var buttonOpacity = ButtonStyleSettings.defaultButtonOpacity

    var body: some View {
        Form {
            // MARK: 색상
            Section {
                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible()), count: 4),
                    spacing: 14
                ) {
                    ForEach(ButtonStyleSettings.palette, id: \.self) { hex in
                        colorSwatch(hex)
                    }
                }
                .padding(.vertical, 6)
            } header: {
                Text("버튼 색상")
            }

            // MARK: 크기
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("버튼 크기")
                        Spacer()
                        Text(String(format: "%.0f%%", buttonSizeScale * 100))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }

                    HStack(spacing: 12) {
                        Image(systemName: "textformat.size.smaller")
                            .foregroundStyle(.secondary)
                        Slider(
                            value: $buttonSizeScale,
                            in: ButtonStyleSettings.sizeRange,
                            step: ButtonStyleSettings.sizeStep
                        )
                        Image(systemName: "textformat.size.larger")
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)

                Button("기본 크기로 되돌리기") {
                    buttonSizeScale = ButtonStyleSettings.defaultSizeScale
                }
            } header: {
                Text("버튼 크기")
            }

            // MARK: 모양
            Section {
                Picker("모양", selection: $buttonShapeRaw) {
                    ForEach(ButtonShapeOption.allCases) { shape in
                        Text(shape.label).tag(shape.rawValue)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.vertical, 4)
            } header: {
                Text("버튼 모양")
            }

            // MARK: 진하기
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("버튼 진하기")
                        Spacer()
                        Text(String(format: "%.0f%%", buttonOpacity * 100))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }

                    HStack(spacing: 12) {
                        Image(systemName: "circle.dotted")
                            .foregroundStyle(.secondary)
                        Slider(
                            value: $buttonOpacity,
                            in: ButtonStyleSettings.buttonOpacityRange,
                            step: ButtonStyleSettings.buttonOpacityStep
                        )
                        Image(systemName: "circle.fill")
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
            } header: {
                Text("버튼 진하기")
            } footer: {
                Text("배경 사진 위에서 버튼이 잘 안 보이면 진하게 올리세요.")
            }
        }
        .navigationTitle("버튼 꾸미기")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// 색 하나를 나타내는 동그란 견본. 지금 고른 색엔 체크 표시가 뜬다.
    private func colorSwatch(_ hex: String) -> some View {
        let isSelected = (hex == buttonColorHex)

        return Circle()
            .fill(Color(hex: hex))
            .frame(height: 44)
            .overlay {
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.headline.bold())
                        .foregroundStyle(.white)
                }
            }
            .overlay {
                Circle()
                    .strokeBorder(Color.primary.opacity(isSelected ? 0.5 : 0), lineWidth: 2)
            }
            .contentShape(Circle())
            .onTapGesture {
                buttonColorHex = hex
            }
    }
}
