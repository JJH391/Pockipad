//
//  UserPreset.swift
//  Pockipad
//
//  '내 프리셋' = 사용자가 지금 맞춰둔 설정을 통째로 저장해뒀다가
//  나중에 그대로 되돌릴 수 있는 슬롯. 최대 3개까지.
//
//  추천 프리셋(MousePreset)은 앱이 미리 정해둔 고정값이라면,
//  내 프리셋(UserPreset)은 사용자가 만들어 저장하는 것이라 개수가 늘고 준다.
//  그래서 파일에 저장하는 '저장소(Store)'를 따로 둔다.
//

import Combine
import SwiftUI

/// 사용자가 저장한 프리셋 하나. 지금 설정값을 그대로 담는다.
struct UserPreset: Codable, Identifiable {
    var id: String = UUID().uuidString
    var name: String

    // 아래 값들이 저장/복원되는 설정. 각각 @AppStorage 열쇠와 짝을 이룬다.
    var shapeRaw: String      // buttonShape
    var colorHex: String      // buttonColorHex
    var sizeScale: Double      // buttonSizeScale
    var buttonOpacity: Double  // buttonOpacity
    var layoutRaw: String      // controlLayout (위치+크기 JSON)
}

/// 내 프리셋들을 저장/불러오기 해주는 곳. 최대 3개.
/// @AppStorage 대신 직접 UserDefaults를 다루는 이유: 목록(배열)을 통째로 다뤄야 해서.
final class UserPresetStore: ObservableObject {
    /// 최대 저장 개수
    static let maxCount = 3

    /// 지금 저장돼 있는 프리셋들. 화면이 이 값을 지켜보다가 바뀌면 다시 그린다.
    @Published private(set) var presets: [UserPreset] = []

    private let key = "userPresets"

    init() { load() }

    /// 슬롯이 꽉 찼는지 (3개면 더 못 담는다).
    var isFull: Bool { presets.count >= Self.maxCount }

    /// 새 프리셋을 추가한다. 꽉 찼으면 무시.
    func add(_ preset: UserPreset) {
        guard !isFull else { return }
        presets.append(preset)
        persist()
    }

    /// 프리셋 하나를 지운다.
    func delete(_ preset: UserPreset) {
        presets.removeAll { $0.id == preset.id }
        persist()
    }

    // MARK: - 파일에 담고 꺼내기 (JSON 문자열로)

    private func load() {
        guard let text = UserDefaults.standard.string(forKey: key),
              let data = text.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([UserPreset].self, from: data) else {
            return
        }
        presets = decoded
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(presets),
              let text = String(data: data, encoding: .utf8) else { return }
        UserDefaults.standard.set(text, forKey: key)
    }
}
