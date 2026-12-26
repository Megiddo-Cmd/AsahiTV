# AsahiTV 아키텍처

```
[스마트폰 앱] --WebSocket JSON--> [Remote Server (Python)]
                                      |  Unix socket JSON (줄 단위)
[TV Shell (Qt/QML)] <-----------------+--> [입력 백엔드: null/uinput]
        |
        +-- AppModel: .desktop 탐색 (시스템 + ~/.local/share/applications)
        +-- SystemActions: 전원/Steam/제어센터(pactl·nmcli·bluetoothctl·backlight)
        +-- GamepadReader: Linux joystick
        +-- MediaModel: 로컬 미디어 탐색
```

입력은 세 경로가 모두 같은 `move()/activateFocused()/goBack()` 라우팅을 탑니다:
키보드, 게임패드, 스마트폰 리모컨. 마우스/Glass Cursor는 포인터 모드입니다.

홈 화면 포커스 존:

- zone 0: Dock (즐겨찾기·자주 쓰는 앱 + 시스템 항목, Steam 포함)
- zone 1: 추가 앱 행 (Dock 아래에서 슬라이드·페이드로 열림, 동적 구성)

제어센터(Main 오버레이): C 키 / 게임패드 Start·X / 리모컨 `control` 키 / 홈 ☰ 버튼.
