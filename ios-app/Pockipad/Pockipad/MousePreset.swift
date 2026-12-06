//
//  MousePreset.swift
//  Pockipad
//
//  '프리셋' = 버튼 모양·색·크기·배치를 한 번에 세팅해주는 추천 세트.
//  지금까지는 사용자가 색·크기·모양·위치를 하나하나 맞춰야 했는데,
//  프리셋을 탭하면 아래 값들을 통째로 덮어써서 단번에 바뀐다.
//
//  여기서는 '프리셋이 뭐가 있고 각각 어떤 값인지'만 정의한다.
//  실제로 적용하는(=@AppStorage에 써넣는) 일은 설정 화면이 한다.
//

import SwiftUI

/// 프리셋 하나. 버튼 겉모습 + 배치를 한 덩어리로 담는다.
struct MousePreset: Identifiable {
    /// 저장/구분용 식별자
    let id: String

    /// 설정 화면 카드에 보일 이름
    let name: String

    /// 이름 아래 한 줄 설명
    let subtitle: String

    /// 카드에 보일 아이콘 (SF Symbols 이름)
    let iconSystemName: String

    // 아래 4가지가 이 프리셋이 덮어쓰는 값들.
    // ContentView·SettingsView가 쓰는 @AppStorage 열쇠와 1:1로 대응한다.
    let shape: ButtonShapeOption      // buttonShape
    let colorHex: String              // buttonColorHex
    let sizeScale: Double             // buttonSizeScale (전체 크기)
    let layout: ControlLayout         // controlLayout (버튼별 위치 + 크기)
}

extension MousePreset {
    /// 설정 화면에 보여줄 전체 프리셋 목록.
    static let all: [MousePreset] = [.basic, .bigSimple]

    // MARK: - 기본형

    /// 지금 쓰던 기본 배치 그대로. '초기화' 겸용으로도 쓸 수 있다.
    static let basic = MousePreset(
        id: "basic",
        name: "기본형",
        subtitle: "처음 배치 그대로",
        iconSystemName: "square.grid.2x2",
        shape: .rounded,
        colorHex: ButtonStyleSettings.defaultColorHex,
        sizeScale: 1.0,
        layout: .default
    )

    // MARK: - 큼직 심플

    /// 좌/우클릭을 큼직한 알약 모양으로, 나머지는 작게 밀어둔 배치.
    /// 처음 쓰는 사람이 헷갈리지 않게 '많이 쓰는 두 버튼'을 크게 강조한다.
    static let bigSimple = MousePreset(
        id: "bigSimple",
        name: "큼직 심플",
        subtitle: "좌·우클릭 크게, 나머지 작게",
        iconSystemName: "cursorarrow.click.2",
        shape: .capsule,
        colorHex: ButtonStyleSettings.defaultColorHex,
        sizeScale: 1.0,
        layout: ControlLayout(
            positions: [
                ControlButtonKind.leftClick.rawValue:  CGPoint(x: 0.30, y: 0.86),
                ControlButtonKind.rightClick.rawValue: CGPoint(x: 0.70, y: 0.86),
                ControlButtonKind.drag.rawValue:       CGPoint(x: 0.50, y: 0.68),
                ControlButtonKind.back.rawValue:       CGPoint(x: 0.14, y: 0.68),
                ControlButtonKind.forward.rawValue:    CGPoint(x: 0.30, y: 0.68),
                ControlButtonKind.scrollUp.rawValue:   CGPoint(x: 0.89, y: 0.36),
                ControlButtonKind.scrollDown.rawValue: CGPoint(x: 0.89, y: 0.52),
            ],
            scales: [
                ControlButtonKind.leftClick.rawValue:  1.6,
                ControlButtonKind.rightClick.rawValue: 1.6,
                ControlButtonKind.drag.rawValue:       0.85,
                ControlButtonKind.back.rawValue:       0.8,
                ControlButtonKind.forward.rawValue:    0.8,
                ControlButtonKind.scrollUp.rawValue:   0.9,
                ControlButtonKind.scrollDown.rawValue: 0.9,
            ]
        )
    )
}
