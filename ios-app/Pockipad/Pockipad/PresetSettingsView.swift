//
//  PresetSettingsView.swift
//  Pockipad
//
//  설정 > 프리셋 화면.
//  위: 앱이 미리 정해둔 '추천 프리셋'(MousePreset).
//  아래: 사용자가 지금 설정을 저장해두는 '내 프리셋'(UserPreset, 최대 3개).
//

import SwiftUI

struct PresetSettingsView: View {

    /// 내 프리셋 저장소. 상위 설정 화면에서 같은 것을 넘겨받는다.
    @ObservedObject var userPresets: UserPresetStore

    // 프리셋이 덮어쓰는(그리고 저장할 때 읽어오는) 설정값들.
    // 메인 화면·다른 설정 화면과 같은 열쇠라 값이 공유된다.
    @AppStorage("buttonShape") private var buttonShapeRaw = ButtonStyleSettings.defaultShape.rawValue
    @AppStorage("buttonColorHex") private var buttonColorHex = ButtonStyleSettings.defaultColorHex
    @AppStorage("buttonSizeScale") private var buttonSizeScale = ButtonStyleSettings.defaultSizeScale
    @AppStorage("buttonOpacity") private var buttonOpacity = ButtonStyleSettings.defaultButtonOpacity
    @AppStorage("controlLayout") private var controlLayoutRaw = ""

    /// '현재 설정 저장' 이름 입력 창이 열려 있는지
    @State private var showNameAlert = false

    /// 이름 입력 창에 담기는 글자
    @State private var newName = ""

    var body: some View {
        Form {
            // MARK: 추천 프리셋
            Section {
                ForEach(MousePreset.all) { preset in
                    Button {
                        apply(preset)
                    } label: {
                        presetRow(
                            icon: preset.iconSystemName,
                            tint: Color(hex: preset.colorHex),
                            name: preset.name,
                            subtitle: preset.subtitle
                        )
                    }
                    .buttonStyle(.plain)
                }
            } header: {
                Text("추천 프리셋")
            } footer: {
                Text("탭하면 버튼 모양·크기·색·배치가 한 번에 바뀝니다.")
            }

            // MARK: 내 프리셋
            Section {
                if userPresets.presets.isEmpty {
                    Text("저장된 프리셋이 없어요.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(userPresets.presets) { preset in
                        Button {
                            apply(preset)
                        } label: {
                            presetRow(
                                icon: "bookmark.fill",
                                tint: Color(hex: preset.colorHex),
                                name: preset.name,
                                subtitle: "내가 저장한 설정"
                            )
                        }
                        .buttonStyle(.plain)
                    }
                    // 왼쪽으로 밀면 삭제
                    .onDelete { indexSet in
                        indexSet.map { userPresets.presets[$0] }.forEach(userPresets.delete)
                    }
                }

                // 슬롯이 꽉 차면(3개) 저장 버튼을 아예 숨긴다.
                // 나중에 유료 기능으로 개수 제한을 풀 예정.
                if !userPresets.isFull {
                    Button {
                        newName = "내 프리셋 \(userPresets.presets.count + 1)"
                        showNameAlert = true
                    } label: {
                        Label("현재 설정을 프리셋으로 저장", systemImage: "plus.circle")
                    }
                }
            } header: {
                Text("내 프리셋")
            } footer: {
                Text(userPresets.isFull
                     ? "슬롯 \(UserPresetStore.maxCount)개를 모두 썼어요. 지우려면 왼쪽으로 밀어주세요."
                     : "지금 맞춰둔 색·크기·모양·배치를 통째로 저장해요. 왼쪽으로 밀면 지웁니다. (최대 \(UserPresetStore.maxCount)개)")
            }
        }
        .navigationTitle("프리셋")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { EditButton() }
        .alert("프리셋 이름", isPresented: $showNameAlert) {
            TextField("이름", text: $newName)
            Button("저장") { saveCurrent() }
            Button("취소", role: .cancel) { }
        } message: {
            Text("지금 설정을 이 이름으로 저장합니다.")
        }
    }

    // MARK: - 프리셋 목록 한 줄 모양

    private func presetRow(icon: String, tint: Color, name: String, subtitle: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(tint)
                .frame(width: 34)

            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.headline)
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Image(systemName: "arrow.down.circle")
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())   // 줄 전체가 눌리게
    }

    // MARK: - 적용 / 저장

    /// 추천 프리셋을 실제 설정에 써넣는다. (진하기는 건드리지 않는다)
    private func apply(_ preset: MousePreset) {
        buttonShapeRaw = preset.shape.rawValue
        buttonColorHex = preset.colorHex
        buttonSizeScale = preset.sizeScale
        controlLayoutRaw = preset.layout.encoded()
        Haptics.firm()
    }

    /// 내 프리셋을 실제 설정에 써넣는다. (저장해둔 진하기까지 함께 복원)
    private func apply(_ preset: UserPreset) {
        buttonShapeRaw = preset.shapeRaw
        buttonColorHex = preset.colorHex
        buttonSizeScale = preset.sizeScale
        buttonOpacity = preset.buttonOpacity
        controlLayoutRaw = preset.layoutRaw
        Haptics.firm()
    }

    /// 지금 설정을 새 프리셋으로 저장한다.
    private func saveCurrent() {
        let name = newName.trimmingCharacters(in: .whitespaces)
        let preset = UserPreset(
            name: name.isEmpty ? "내 프리셋 \(userPresets.presets.count + 1)" : name,
            shapeRaw: buttonShapeRaw,
            colorHex: buttonColorHex,
            sizeScale: buttonSizeScale,
            buttonOpacity: buttonOpacity,
            layoutRaw: controlLayoutRaw.isEmpty ? ControlLayout.default.encoded() : controlLayoutRaw
        )
        userPresets.add(preset)
        Haptics.tap()
    }
}
