"""
Pockipad 맥 서버 — Phase 1-1
아이폰이 접속할 수 있도록 '귀를 열고' 기다린다.
아직 커서는 움직이지 않는다. 통신이 되는지만 확인하는 단계.

실행: ./venv/bin/python server.py
종료: Control + C
"""

import asyncio
import socket
import sys

from websockets.asyncio.server import serve

import bonjour
import mouse

PORT = 8765

# 파이썬은 출력을 모아뒀다가 한꺼번에 내보내는 습관이 있다.
# 그러면 아이폰이 연결돼도 화면에 바로 안 뜬다. 한 줄씩 즉시 출력하게 바꾼다.
sys.stdout.reconfigure(line_buffering=True)


def get_my_ip() -> str:
    """맥이 Wi-Fi에서 사용 중인 IP 주소를 알아낸다.

    실제로 데이터를 보내지는 않는다. 소켓에게 '8.8.8.8로 가려면 어느 길로 가?'
    라고 물어보면, 운영체제가 사용할 네트워크 카드를 골라주는 걸 이용한 방법.
    """
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        s.connect(("8.8.8.8", 80))
        return s.getsockname()[0]
    except OSError:
        return "127.0.0.1"
    finally:
        s.close()


async def handle_client(websocket):
    """아이폰 한 대가 접속할 때마다 이 함수가 실행된다.

    이 함수가 살아있는 동안 = 아이폰이 연결되어 있는 동안.
    함수가 끝나면 = 연결이 끊긴 것.
    """
    print("\n📱 아이폰 연결됨!")

    # 아이폰에게 '나 잘 받았어'라고 인사를 보낸다.
    # 아이폰 화면에 '연결됨'을 띄우는 근거가 된다.
    await websocket.send("WELCOME")

    try:
        # 아이폰이 보내는 메시지를 계속 받는다.
        # 연결이 끊기면 이 for 문이 저절로 끝난다.
        async for message in websocket:
            handle_message(message)
    finally:
        # 드래그 도중에 연결이 끊기면 맥의 마우스 버튼이 눌린 채로 남아버린다.
        # 그러면 맥이 먹통처럼 보인다. 무조건 놓아준다.
        mouse.set_drag(False)
        print("👋 아이폰 연결 끊김\n")


def handle_message(message: str) -> None:
    """아이폰이 보낸 메시지 한 개를 해석해서 실행한다.

    약속한 형식:
        M:dx,dy   →  커서를 dx, dy 만큼 움직여라   (예: "M:3.5,-1.2")
        C:left    →  왼쪽 버튼 클릭
        C:right   →  오른쪽 버튼 클릭
        S:amount  →  amount만큼 스크롤 (양수=위로, 음수=아래로)
        N:back    →  뒤로가기
        N:forward →  앞으로가기
        C:double  →  더블클릭
        D:on      →  왼쪽 버튼을 누른 채 유지 (드래그 시작)
        D:off     →  왼쪽 버튼 놓기 (드래그 끝)

    커서 이동은 손가락을 문지르는 동안 초당 수십~수백 번 날아온다.
    그래서 메시지를 최대한 짧게 만들었다. 글자가 짧을수록 빠르다.
    """
    if message.startswith("M:"):
        try:
            dx_text, dy_text = message[2:].split(",")
            mouse.move_by(float(dx_text), float(dy_text))
        except ValueError:
            print(f"   ⚠️ 해석 실패 → {message}")
    elif message == "C:double":
        mouse.double_click()
        print("   🖱️ 더블클릭")
    elif message.startswith("C:"):
        button = message[2:]
        mouse.click(button)
        print(f"   🖱️ {button} 클릭")
    elif message.startswith("D:"):
        active = message[2:] == "on"
        mouse.set_drag(active)
        print(f"   ✊ 드래그 {'시작' if active else '끝'}")
    elif message.startswith("S:"):
        try:
            mouse.scroll(int(float(message[2:])))
        except ValueError:
            print(f"   ⚠️ 해석 실패 → {message}")
    elif message.startswith("N:"):
        mouse.navigate(message[2:])
        print(f"   ↔️ {message[2:]}")
    else:
        # 아직 약속하지 않은 메시지 (예: 테스트용 TAP)
        print(f"   받음 → {message}")


async def main():
    ip = get_my_ip()

    # 커서를 움직일 수 있는 상태인지 미리 확인한다.
    # 권한이 없으면 macOS가 '조용히 무시'하기 때문에, 여기서 미리 알려주지 않으면
    # 나중에 '연결은 됐는데 커서가 안 움직이네?' 하고 한참 헤매게 된다.
    can_move = mouse.has_permission()

    # Bonjour로 이 맥을 Wi-Fi에 광고한다. 아이폰이 IP 없이도 찾을 수 있게.
    zeroconf = await bonjour.advertise(ip, PORT)

    try:
        # 0.0.0.0 = '어느 네트워크로 들어오든 다 받겠다'는 뜻.
        # 127.0.0.1로 하면 맥 자기 자신만 접속 가능해서 아이폰이 못 들어온다.
        async with serve(handle_client, "0.0.0.0", PORT):
            print("=" * 46)
            print("  🖱️  Pockipad 서버 실행 중")
            print("=" * 46)
            print(f"  아이폰에 입력할 주소:  {ip}")
            print(f"  포트:                 {PORT}")
            print(f"  커서 제어 권한:        {'✅ 있음' if can_move else '❌ 없음'}")
            print(f"  자동 검색(Bonjour):   📡 방송 중")
            print()
            print("  아이폰과 맥이 같은 Wi-Fi에 있어야 합니다.")
            print("  아이폰 앱에서 '맥 찾기'를 누르면 자동으로 잡힙니다.")
            print("  종료하려면 Control + C")
            print("=" * 46)

            if not can_move:
                print(mouse.PERMISSION_GUIDE)

            await asyncio.get_running_loop().create_future()  # 영원히 대기
    finally:
        # 서버를 끌 때 광고도 깔끔히 멈춘다.
        await bonjour.stop(zeroconf)


if __name__ == "__main__":
    try:
        asyncio.run(main())
    except KeyboardInterrupt:
        print("\n서버를 종료합니다.")
    except OSError as e:
        # 서버를 끄지 않고 또 켰을 때 나는 에러. 초보자가 가장 자주 겪는다.
        if e.errno == 48:
            print(f"\n⚠️  {PORT}번 포트를 이미 쓰고 있습니다.")
            print("   서버가 이미 켜져 있을 가능성이 큽니다.")
            print("   다른 터미널 창을 확인하거나, 아래 명령으로 정리하세요:\n")
            print(f"   pkill -f server.py\n")
        else:
            raise
