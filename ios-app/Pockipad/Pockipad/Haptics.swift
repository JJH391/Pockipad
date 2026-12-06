//
//  Haptics.swift
//  Pockipad
//
//  진동으로 '눌렸다'는 촉감을 만들어준다.
//  실제 마우스의 '딸깍' 느낌을 유리 화면에서 흉내내는 것.
//

import UIKit

enum Haptics {

    /// 진동을 미리 준비시켜두는 도구.
    ///
    /// 매번 새로 만들면 첫 진동이 수십 ms 늦게 터져서 '눌렀는데 반응이 늦네' 하고
    /// 느껴진다. 하나를 계속 재사용하고 미리 예열해두면 즉각 반응한다.
    private static let light = UIImpactFeedbackGenerator(style: .light)
    private static let medium = UIImpactFeedbackGenerator(style: .medium)

    /// 곧 진동을 쓸 것 같을 때 미리 깨워둔다. (손가락을 화면에 댄 순간 등)
    static func prepare() {
        light.prepare()
        medium.prepare()
    }

    /// 가볍게 톡 — 클릭, 뒤로가기 같은 일반 동작
    static func tap() {
        light.impactOccurred()
        light.prepare()   // 다음 진동도 즉각 반응하도록 다시 예열
    }

    /// 조금 묵직하게 — 더블클릭, 드래그 시작/끝처럼 '상태가 바뀌는' 동작
    static func firm() {
        medium.impactOccurred()
        medium.prepare()
    }
}
