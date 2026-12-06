//
//  ControlLayout.swift
//  Pockipad
//
//  버튼들을 화면 어디에 둘지(위치)를 다룬다.
//  위치는 픽셀이 아니라 '캔버스 대비 비율(0~1)'로 저장한다.
//  그래야 아이폰 기종이 바뀌어 화면 크기가 달라도 배치가 유지된다.
//

import SwiftUI

/// 자유 배치 대상이 되는 버튼들.
enum ControlButtonKind: String, CaseIterable, Identifiable {
    case back        // 뒤로
    case forward     // 앞으로
    case leftClick   // 좌클릭
    case rightClick  // 우클릭
    case drag        // 드래그 잠금
    case scrollUp    // 위로 스크롤
    case scrollDown  // 아래로 스크롤

    var id: String { rawValue }
}

/// 각 버튼의 위치(비율 좌표)와 크기 배율을 담는다.
struct ControlLayout {
    /// 버튼 종류(rawValue) → 캔버스 안에서의 중심 위치 (x, y 모두 0~1)
    var positions: [String: CGPoint]

    /// 버튼 종류(rawValue) → 그 버튼만의 크기 배율. 없으면 1.0(기본 크기).
    var scales: [String: Double] = [:]

    /// 특정 버튼의 크기 배율을 꺼낸다.
    func scale(for kind: ControlButtonKind) -> Double {
        scales[kind.rawValue] ?? 1.0
    }

    /// 처음 기본 배치 (화면 전체 대비 비율). 아래쪽에 모아두고, 스크롤은 오른쪽.
    /// 위쪽은 비워둬서 사용자가 좌/우클릭을 위로 올릴 수 있게 여지를 준다.
    static let `default` = ControlLayout(positions: [
        ControlButtonKind.leftClick.rawValue:  CGPoint(x: 0.22, y: 0.88),
        ControlButtonKind.rightClick.rawValue: CGPoint(x: 0.50, y: 0.88),
        ControlButtonKind.drag.rawValue:       CGPoint(x: 0.78, y: 0.88),
        ControlButtonKind.back.rawValue:       CGPoint(x: 0.30, y: 0.72),
        ControlButtonKind.forward.rawValue:    CGPoint(x: 0.58, y: 0.72),
        ControlButtonKind.scrollUp.rawValue:   CGPoint(x: 0.88, y: 0.30),
        ControlButtonKind.scrollDown.rawValue: CGPoint(x: 0.88, y: 0.46),
    ])

    /// 특정 버튼의 위치를 꺼낸다. 없으면 기본값으로.
    func position(for kind: ControlButtonKind) -> CGPoint {
        positions[kind.rawValue]
            ?? ControlLayout.default.positions[kind.rawValue]
            ?? CGPoint(x: 0.5, y: 0.5)
    }
}

// MARK: - 저장/불러오기 (@AppStorage에는 글자만 담기므로 JSON 문자열로 바꾼다)

extension ControlLayout {
    /// 저장용 중간 형태. 위치와 크기를 한 덩어리로 담는다.
    private struct Stored: Codable {
        var positions: [String: [Double]]
        var scales: [String: Double]
    }

    /// 위치·크기를 저장용 문자열로 바꾼다.
    func encoded() -> String {
        let stored = Stored(
            positions: positions.mapValues { [Double($0.x), Double($0.y)] },
            scales: scales
        )
        guard let data = try? JSONEncoder().encode(stored),
              let text = String(data: data, encoding: .utf8) else {
            return ""
        }
        return text
    }

    /// 저장된 문자열을 다시 되돌린다. 깨졌으면 기본 배치로.
    static func decoded(from text: String) -> ControlLayout {
        guard let data = text.data(using: .utf8) else { return .default }

        // 새 형식: 위치 + 크기가 함께 담긴 형태
        if let stored = try? JSONDecoder().decode(Stored.self, from: data) {
            var result = ControlLayout.default
            for (key, xy) in stored.positions where xy.count == 2 {
                result.positions[key] = CGPoint(x: xy[0], y: xy[1])
            }
            result.scales = stored.scales
            return result
        }

        // 옛 형식: 위치만 있던 평평한 딕셔너리 (크기 기능 넣기 전에 저장된 것)
        if let flat = try? JSONDecoder().decode([String: [Double]].self, from: data) {
            var result = ControlLayout.default
            for (key, xy) in flat where xy.count == 2 {
                result.positions[key] = CGPoint(x: xy[0], y: xy[1])
            }
            return result
        }

        return .default
    }
}
