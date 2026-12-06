//
//  ButtonStyleSettings.swift
//  Pockipad
//
//  버튼 겉모습(색·크기·모양) 설정의 기준값과 도구를 모아둔다.
//  감도를 SensitivitySettings에 모아둔 것과 같은 이유.
//

import SwiftUI

enum ButtonStyleSettings {
    /// iOS 기본 파랑. 색을 안 골랐을 때 쓰는 기본값.
    static let defaultColorHex = "007AFF"

    /// 사용자가 고를 수 있는 색 팔레트 (색상 코드).
    static let palette: [String] = [
        "007AFF", // 파랑
        "34C759", // 초록
        "FF9500", // 주황
        "FF3B30", // 빨강
        "AF52DE", // 보라
        "FF2D55", // 분홍
        "5AC8FA", // 하늘
        "8E8E93", // 회색
    ]

    // MARK: - 크기

    /// 버튼 크기 배율. 1.0 = 기본. 이 값을 아래 기본 높이에 곱해서 크기를 정한다.
    static let defaultSizeScale: Double = 1.0
    static let sizeRange: ClosedRange<Double> = 0.7...1.5
    static let sizeStep: Double = 0.05

    /// 배율 1.0일 때의 기본 높이 (지금까지 쓰던 값 그대로).
    static let baseClickHeight: CGFloat = 64
    static let baseNavHeight: CGFloat = 36

    // MARK: - 모양

    static let defaultShape = ButtonShapeOption.rounded

    // MARK: - 배경 사진(스킨)

    /// 배경 사진의 진하기. 너무 진하면 버튼이 안 보여서 기본을 중간쯤에 둔다.
    static let defaultSkinOpacity: Double = 0.5
    static let skinOpacityRange: ClosedRange<Double> = 0.1...1.0
    static let skinOpacityStep: Double = 0.05

    // MARK: - 버튼 불투명도

    /// 버튼 배경의 진하기. 높일수록 버튼이 또렷해져 배경 사진 위에서도 잘 보인다.
    /// 기본을 꽤 진하게 둬서 처음부터 잘 보이게 한다.
    static let defaultButtonOpacity: Double = 0.85
    static let buttonOpacityRange: ClosedRange<Double> = 0.1...1.0
    static let buttonOpacityStep: Double = 0.05
}

/// 버튼 모서리 모양. rawValue를 그대로 저장(@AppStorage)에 쓴다.
enum ButtonShapeOption: String, CaseIterable, Identifiable {
    case square   // 각진 사각형
    case rounded  // 기본 (둥근 모서리)
    case capsule  // 알약형

    var id: String { rawValue }

    /// 설정 화면 선택지에 보일 이름
    var label: String {
        switch self {
        case .square:  return "각진"
        case .rounded: return "기본"
        case .capsule: return "알약"
        }
    }

    /// SwiftUI 버튼에 실제로 적용할 테두리 모양
    var borderShape: ButtonBorderShape {
        switch self {
        case .square:  return .roundedRectangle(radius: 4)
        case .rounded: return .roundedRectangle(radius: 14)
        case .capsule: return .capsule
        }
    }

    /// 직접 스타일링할 때 쓰는 모서리 곡률.
    /// 알약형은 아주 큰 값을 줘서 높이의 절반으로 깎이게 한다(= 알약 모양).
    var cornerRadius: CGFloat {
        switch self {
        case .square:  return 6
        case .rounded: return 14
        case .capsule: return 999
        }
    }
}

extension Color {
    /// "007AFF" 또는 "#007AFF" 같은 색상 코드로 색을 만든다.
    ///
    /// 형식이 이상하면 파란색으로 대체한다. 저장된 값이 깨져도 앱이 죽지 않게.
    init(hex: String) {
        let cleaned = hex
            .trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: "#", with: "")

        var value: UInt64 = 0
        guard cleaned.count == 6,
              Scanner(string: cleaned).scanHexInt64(&value) else {
            self = .blue
            return
        }

        // 앞 2자리=빨강, 가운데 2자리=초록, 뒤 2자리=파랑. 각각 0~255를 0~1로 바꾼다.
        self = Color(
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }
}
