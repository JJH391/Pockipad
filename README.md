# Pockipad

아이폰을 맥의 마우스/터치패드로 쓰는 앱입니다. 같은 Wi-Fi 안에서 WebSocket으로 통신하며, 서버 비용이 들지 않습니다.

```
📱 iPhone 앱 (SwiftUI)                 💻 Mac 서버 (Python)
   손가락 이동량(delta)을 계산   ──▶     Quartz로 커서·클릭·스크롤 실행
        └──────── 같은 Wi-Fi / WebSocket (포트 8765) ────────┘
```

절대 좌표가 아니라 **이동량(delta)** 을 보내므로 아이폰과 맥의 화면 크기가 달라도 됩니다.

## 기능

- 터치패드 이동, 탭 = 좌클릭, 두 번 탭 = 더블클릭
- 좌/우클릭, 드래그 잠금, 스크롤, 뒤로/앞으로 가기 버튼
- 햅틱 피드백
- 같은 Wi-Fi의 맥 자동 검색 (Bonjour) — IP 입력 불필요
- 감도 조절, 버튼 색·크기·모양·진하기, 버튼 자유 배치와 버튼별 크기
- 배경 사진(스킨) — 위치 이동·확대 지원
- 프리셋

## 실행 방법

### 1. 맥 서버

```bash
cd mac-server
python3 -m venv venv
./venv/bin/pip install -r requirements.txt
./venv/bin/python server.py
```

서버가 커서를 움직이려면 **시스템 설정 → 개인정보 보호 및 보안 → 손쉬운 사용** 에서
서버를 실행한 앱(예: 터미널)을 허용해야 합니다. 허용 후 그 앱을 완전히 종료했다가 다시 실행하세요.

### 2. 아이폰 앱

1. `ios-app/Pockipad/Pockipad.xcodeproj` 를 Xcode로 엽니다.
2. **Signing & Capabilities** 에서 본인의 Team을 고르고, Bundle Identifier를 본인 것으로 바꿉니다.
3. 아이폰을 연결해 실행합니다. (터치패드 테스트는 시뮬레이터로 불가 — 실기기 필요)
4. 맥과 아이폰을 같은 Wi-Fi에 두고, 앱의 **찾은 맥** 목록에서 맥을 탭합니다.

무료 Apple ID로도 설치할 수 있습니다(7일마다 재설치 필요).

## 구조

```
mac-server/
  server.py     WebSocket 서버, 메시지 처리
  mouse.py      Quartz로 커서·클릭·드래그·스크롤·단축키 실행
  bonjour.py    Bonjour(mDNS)로 서버를 같은 Wi-Fi에 광고
ios-app/Pockipad/
  Pockipad/     SwiftUI 앱 소스
```

## 통신 규약

| 메시지 | 방향 | 뜻 |
|---|---|---|
| `WELCOME` | 맥→폰 | 접속 확인 |
| `M:dx,dy` | 폰→맥 | 커서 이동량 |
| `C:left` / `C:right` / `C:double` | 폰→맥 | 좌클릭 / 우클릭 / 더블클릭 |
| `S:amount` | 폰→맥 | 스크롤 (양수=위, 음수=아래) |
| `N:back` / `N:forward` | 폰→맥 | 뒤로 / 앞으로 |
| `D:on` / `D:off` | 폰→맥 | 드래그 잠금 켜기 / 끄기 |
