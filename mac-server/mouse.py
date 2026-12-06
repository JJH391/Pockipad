"""
맥의 마우스를 조작하는 기능만 모아둔 파일.
서버(server.py)는 '통신'만, 이 파일은 '마우스 조작'만 담당한다.

아이폰 앱에서 통신(MouseClient)과 화면(ContentView)을 나눈 것과 같은 이유.
"""

import time

import Quartz


def current_position() -> tuple[float, float]:
    """지금 커서가 어디 있는지 알아낸다."""
    p = Quartz.CGEventGetLocation(Quartz.CGEventCreate(None))
    return p.x, p.y


# 지금 왼쪽 버튼이 눌린 채로 유지되고 있는지 (드래그 중인지) 기억한다.
# 드래그 중에는 커서 이동을 '움직임'이 아니라 '끌기'로 보내야 하기 때문에 필요하다.
_is_dragging = False


def move_to(x: float, y: float) -> None:
    """커서를 화면의 특정 지점으로 옮긴다.

    화면 밖 좌표를 넣어도 macOS가 알아서 화면 가장자리로 잘라주므로
    따로 범위 검사를 하지 않아도 된다.

    드래그 중이라면 '단순 이동'이 아니라 '끌기' 이벤트로 보낸다.
    이걸 구분하지 않으면 파일을 끌거나 텍스트를 선택할 때 앱이 알아채지 못한다.
    """
    kind = Quartz.kCGEventLeftMouseDragged if _is_dragging else Quartz.kCGEventMouseMoved

    event = Quartz.CGEventCreateMouseEvent(
        None,                          # 기본 이벤트 소스 사용
        kind,                          # 끌기 중이냐 그냥 이동이냐
        (x, y),                        # 목적지
        Quartz.kCGMouseButtonLeft,     # 단순 이동에는 안 쓰이지만 형식상 필요
    )
    # kCGHIDEventTap = 진짜 마우스를 꽂은 것처럼 가장 낮은 단계에서 주입한다.
    # 그래야 모든 앱이 진짜 마우스 움직임으로 인식한다.
    Quartz.CGEventPost(Quartz.kCGHIDEventTap, event)


def move_by(dx: float, dy: float) -> None:
    """현재 위치에서 '얼마나' 움직일지로 커서를 옮긴다.

    아이폰이 보내주는 건 절대 좌표가 아니라 손가락이 움직인 양(delta)이므로
    실제로 쓰게 될 함수는 이쪽이다.
    """
    x, y = current_position()
    move_to(x + dx, y + dy)


def click(button: str) -> None:
    """지금 커서 위치에서 클릭한다 (누르고-떼기까지 한 번에).

    - Parameter button: "left" 또는 "right"

    마우스 클릭은 실제로는 '누름'과 '뗌', 이벤트가 두 개다.
    둘 다 보내야 앱들이 클릭 한 번으로 인식한다. 하나만 보내면
    '누른 채로 멈춘 상태'가 되어 다음 동작이 전부 드래그로 오해된다.
    """
    x, y = current_position()

    if button == "left":
        down, up, kind = Quartz.kCGEventLeftMouseDown, Quartz.kCGEventLeftMouseUp, Quartz.kCGMouseButtonLeft
    elif button == "right":
        down, up, kind = Quartz.kCGEventRightMouseDown, Quartz.kCGEventRightMouseUp, Quartz.kCGMouseButtonRight
    else:
        return

    down_event = Quartz.CGEventCreateMouseEvent(None, down, (x, y), kind)
    up_event = Quartz.CGEventCreateMouseEvent(None, up, (x, y), kind)

    Quartz.CGEventPost(Quartz.kCGHIDEventTap, down_event)
    Quartz.CGEventPost(Quartz.kCGHIDEventTap, up_event)


def double_click() -> None:
    """더블클릭한다.

    클릭을 그냥 두 번 연달아 보내면 앱은 '따로 떨어진 클릭 두 번'으로 본다.
    '이건 연속된 두 번째 클릭이다'라는 표시(clickState)를 붙여줘야
    파일 열기, 단어 선택 같은 더블클릭 동작이 제대로 작동한다.
    """
    x, y = current_position()

    for click_state in (1, 2):
        for kind in (Quartz.kCGEventLeftMouseDown, Quartz.kCGEventLeftMouseUp):
            event = Quartz.CGEventCreateMouseEvent(
                None, kind, (x, y), Quartz.kCGMouseButtonLeft
            )
            Quartz.CGEventSetIntegerValueField(
                event, Quartz.kCGMouseEventClickState, click_state
            )
            Quartz.CGEventPost(Quartz.kCGHIDEventTap, event)


def set_drag(active: bool) -> None:
    """왼쪽 버튼을 누른 채로 유지하거나(True), 놓는다(False).

    드래그는 '버튼을 누른 채 커서를 움직이는' 동작이다.
    click()은 누름과 뗌을 한꺼번에 보내버려서 그 사이에 끼어들 틈이 없기 때문에,
    누름과 뗌을 따로 보낼 수 있는 이 함수가 필요하다.
    """
    global _is_dragging

    if active == _is_dragging:
        return   # 이미 그 상태면 아무것도 안 한다

    x, y = current_position()
    kind = Quartz.kCGEventLeftMouseDown if active else Quartz.kCGEventLeftMouseUp

    event = Quartz.CGEventCreateMouseEvent(None, kind, (x, y), Quartz.kCGMouseButtonLeft)
    Quartz.CGEventPost(Quartz.kCGHIDEventTap, event)

    _is_dragging = active


def navigate(direction: str) -> None:
    """뒤로가기(⌘[) / 앞으로가기(⌘]) 를 흉내낸다.

    - Parameter direction: "back" 또는 "forward"

    마우스 옆면 버튼(3/4번)을 흉내내는 방법도 있지만, 앱마다 그 버튼을
    인식하는지가 제각각이다. 반면 ⌘[ / ⌘] 는 사파리·크롬·파인더 등
    대부분의 맥 앱이 공통으로 지원하는 단축키라 훨씬 안정적이다.
    """
    key_code = 33 if direction == "back" else 30   # '[' 는 33, ']' 는 30

    down = Quartz.CGEventCreateKeyboardEvent(None, key_code, True)
    up = Quartz.CGEventCreateKeyboardEvent(None, key_code, False)

    # ⌘ 를 누른 채로 키를 누른 것처럼 만들어야 한다.
    Quartz.CGEventSetFlags(down, Quartz.kCGEventFlagMaskCommand)
    Quartz.CGEventSetFlags(up, Quartz.kCGEventFlagMaskCommand)

    Quartz.CGEventPost(Quartz.kCGHIDEventTap, down)
    Quartz.CGEventPost(Quartz.kCGHIDEventTap, up)


def scroll(amount: int) -> None:
    """마우스 휠을 굴린다.

    amount 가 양수면 위로(콘텐츠가 아래로 내려옴), 음수면 아래로 스크롤된다.
    실제 방향은 시스템 설정의 '자연스러운 스크롤'에 따라 반대로 느껴질 수 있다.
    """
    event = Quartz.CGEventCreateScrollWheelEvent(
        None,
        Quartz.kCGScrollEventUnitPixel,   # 픽셀 단위 (줄 단위보다 부드럽다)
        1,                                 # 세로 축 하나만 사용
        amount,
    )
    Quartz.CGEventPost(Quartz.kCGHIDEventTap, event)


def has_permission() -> bool:
    """커서를 조작할 권한이 있는지 실제로 움직여보고 확인한다.

    macOS는 '손쉬운 사용' 권한이 없으면 이벤트를 조용히 무시한다.
    에러도 안 나기 때문에, 직접 움직여보는 것 말고는 확인할 방법이 마땅치 않다.

    사용자가 마침 마우스를 움직이는 중이면 잘못 판단할 수 있어서 3번까지 시도한다.
    """
    for _ in range(3):
        start_x, start_y = current_position()
        target_x, target_y = start_x + 7, start_y   # 7px만 살짝 (눈에 안 띔)

        move_to(target_x, target_y)
        time.sleep(0.05)
        now_x, now_y = current_position()

        move_to(start_x, start_y)   # 반드시 원위치로 돌려놓는다

        if abs(now_x - target_x) < 3 and abs(now_y - target_y) < 3:
            return True

    return False


PERMISSION_GUIDE = """
⚠️  커서를 움직일 권한이 없습니다.

  macOS는 아무 프로그램이나 마우스를 조작하지 못하도록 막아둡니다.
  아래 순서로 '터미널'에게 권한을 주세요.

  1. 시스템 설정 열기
  2. 개인정보 보호 및 보안  →  손쉬운 사용
  3. 목록에서 '터미널'을 켜기
     (목록에 없으면  +  버튼 → 응용 프로그램 → 유틸리티 → 터미널)
  4. 터미널을 완전히 껐다가 다시 켜기   ← 이 단계를 빼먹으면 적용이 안 됩니다
  5. 서버를 다시 실행

  ※ Xcode에서 실행하는 게 아니라 '터미널'에서 실행 중이므로 터미널에 권한을 줍니다.
"""
