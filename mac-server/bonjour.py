"""
Bonjour(mDNS)로 이 맥 서버를 같은 Wi-Fi에 '광고'한다.
아이폰이 IP를 몰라도 "Pockipad 서버 여기 있어요"를 자동으로 찾을 수 있게 해준다.

server.py(통신), mouse.py(조작)와 같은 원칙으로 '자동 검색'만 이 파일에 모은다.

※ server.py가 asyncio로 돌아가므로, 동기 버전이 아니라 async 버전을 써야
   같은 이벤트 루프 안에서 충돌 없이 광고할 수 있다.
"""

import socket

from zeroconf import ServiceInfo
from zeroconf.asyncio import AsyncZeroconf

# 아이폰과 맥이 서로 약속한 서비스 이름표. 둘이 똑같아야 서로를 찾는다.
SERVICE_TYPE = "_pockipad._tcp.local."


async def advertise(ip: str, port: int) -> AsyncZeroconf:
    """맥 이름과 주소를 Wi-Fi에 광고하기 시작한다.

    반환한 객체를 나중에 stop()에 넘겨 광고를 멈춘다.
    """
    hostname = socket.gethostname().split(".")[0]

    info = ServiceInfo(
        SERVICE_TYPE,
        name=f"Pockipad ({hostname}).{SERVICE_TYPE}",   # 아이폰 목록에 보일 이름
        addresses=[socket.inet_aton(ip)],               # 맥의 IP 주소
        port=port,
        server=f"{hostname}.local.",
    )

    aiozc = AsyncZeroconf()
    await aiozc.async_register_service(info)
    return aiozc


async def stop(aiozc: AsyncZeroconf) -> None:
    """광고를 멈추고 정리한다. 서버를 끌 때 불러준다."""
    await aiozc.async_close()
