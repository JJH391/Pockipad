//
//  SettingsView.swift
//  Pockipad
//
//  설정 첫 화면. iOS 설정앱처럼 카테고리 한 줄을 눌러 하위 화면으로 타고 들어간다.
//  (예전엔 모든 항목이 이 한 화면에 다 펼쳐져 있어 복잡했다.)
//

import SwiftUI

/// 감도 설정의 기준값들을 한곳에 모아둔다.
/// 여러 파일에서 같은 숫자를 각자 적어두면 나중에 하나만 고치고 나머지를 까먹는다.
enum SensitivitySettings {
    /// 실기기 테스트로 정한 기본값
    static let defaultValue: Double = 2.0
    static let range: ClosedRange<Double> = 0.5...5.0
    static let step: Double = 0.1
}

struct SettingsView: View {

    /// 배경 사진 저장소. 메인 화면과 같은 것을 공유받는다.
    @ObservedObject var skin: SkinStore

    /// 내 프리셋 저장소. 이 화면이 소유하고 하위 프리셋 화면에 넘겨준다.
    @StateObject private var userPresets = UserPresetStore()

    // 첫 화면 오른쪽에 '지금 값'을 미리 보여주기 위해 읽어오는 값들.
    @AppStorage("sensitivity") private var sensitivity = SensitivitySettings.defaultValue
    @AppStorage("buttonColorHex") private var buttonColorHex = ButtonStyleSettings.defaultColorHex

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        PresetSettingsView(userPresets: userPresets)
                    } label: {
                        settingRow("프리셋", icon: "wand.and.stars", tint: .purple)
                    }
                }

                Section {
                    NavigationLink {
                        CursorSettingsView()
                    } label: {
                        settingRow("커서", icon: "cursorarrow.motionlines", tint: .blue,
                                   value: String(format: "%.1f배", sensitivity))
                    }

                    NavigationLink {
                        ButtonAppearanceSettingsView()
                    } label: {
                        settingRow("버튼 꾸미기", icon: "paintpalette", tint: Color(hex: buttonColorHex))
                    }

                    NavigationLink {
                        SkinSettingsView(skin: skin)
                    } label: {
                        settingRow("배경 사진", icon: "photo", tint: .green,
                                   value: skin.image == nil ? "없음" : "있음")
                    }
                }
            }
            .navigationTitle("설정")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("완료") { dismiss() }
                }
            }
        }
    }

    /// 설정 첫 화면의 한 줄. iOS 설정앱처럼 색깔 네모 아이콘 + 제목 (+ 오른쪽에 현재값).
    private func settingRow(_ title: String, icon: String, tint: Color, value: String? = nil) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(tint, in: RoundedRectangle(cornerRadius: 7))

            Text(title)

            Spacer()

            if let value {
                Text(value)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}

/// 설정 > 커서 화면. 감도 하나만 있어 작지만, 규칙상 카테고리로 뺐다.
struct CursorSettingsView: View {

    @AppStorage("sensitivity") private var sensitivity = SensitivitySettings.defaultValue

    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("마우스 감도")
                        Spacer()
                        Text(String(format: "%.1f배", sensitivity))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }

                    HStack(spacing: 12) {
                        Image(systemName: "tortoise")
                            .foregroundStyle(.secondary)
                        Slider(
                            value: $sensitivity,
                            in: SensitivitySettings.range,
                            step: SensitivitySettings.step
                        )
                        Image(systemName: "hare")
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)

                Button("기본값으로 되돌리기") {
                    sensitivity = SensitivitySettings.defaultValue
                }
            } footer: {
                Text("손가락을 움직인 거리에 이 배율을 곱해서 커서를 옮깁니다. 설정 화면을 닫지 않고도 바로 적용되니, 터치패드에서 시험해보며 맞춰보세요.")
            }
        }
        .navigationTitle("커서")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    SettingsView(skin: SkinStore())
}
