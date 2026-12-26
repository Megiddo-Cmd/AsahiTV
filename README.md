# AsahiTV

Ubuntu 위에 올리는 TV 중심 운영체제 프로젝트. Apple TV / tvOS 스타일 Shell을
Qt 6 / QML / C++로 구현하고, 스마트폰 리모컨(React Native/Expo)과
QR 페어링 서버(Python/WebSocket)를 함께 제공한다.

> Apple Music·노래방 기능은 현재 **보류** 상태이며 구현돼 있지 않습니다.

## 구성

| 디렉터리 | 내용 |
|---|---|
| `shell/` | Qt 6/QML/C++ TV Shell (홈 Dock, 앱 라이브러리, 미디어 센터, 설정, 제어센터, 로그인) |
| `remote-server/` | QR 페어링 + WebSocket 리모컨 서버 (Python) |
| `remote-app/` | Android/iOS 공용 리모컨 앱 (React Native + Expo + TypeScript) |
| `iso/` | Ubuntu 기반 부팅 ISO 빌드 스크립트·설정 (실행 가능한 골격) |
| `packaging/` | `.desktop` 등 배포 파일 |
| `docs/` | 설계 문서 |

## 홈 화면 / Dock 동작

- 전체 화면 포스터 배경 + 하단 Dock. Dock에는 즐겨찾기·자주 쓰는 앱과
  앱 라이브러리·미디어 센터·설정·**Steam**(Arcade 대체)·리모컨 연결·종료가 있다.
- 타일은 가로로 긴 포스터(16:9) 형태이며 아이콘 왼쪽 + 이름이 타일 안에 표시된다.
- **Dock에서 아래 방향키**를 누르면 Dock 아래에 추가 앱 목록이 슬라이드·페이드로 열린다.
  좌우로 탐색, Enter 실행, 위 방향키로 Dock 복귀. 마우스/Glass Cursor/게임패드/스마트폰 리모컨도 동일하게 동작.
- 추가 앱은 설치된 앱(`.desktop`)과 사용자 등록 앱을 동적으로 탐색해 구성한다.

## 제어센터

`C` 키, 게임패드 Start/X, 스마트폰 `control` 키, 홈 우상단 ☰ 버튼으로 연다.

- Wi-Fi / Bluetooth / 음소거 / 에어플레인 토글
- 볼륨·밝기 슬라이더
- 설정·리모컨 연결·앱 라이브러리·미디어 센터·전원 메뉴 빠른 실행

모든 토글·슬라이더는 가짜가 아니라 실제 시스템(`pactl`, `nmcli`,
`bluetoothctl`, `/sys/class/backlight`)을 읽고 바꿉니다. 밝기는 백라이트
쓰기 권한이 있는 기기에서만 동작하고, 없으면 "지원 안 함"으로 표시됩니다.

## Shell 빌드·실행

```bash
sudo apt install qt6-base-dev qt6-declarative-dev qt6-multimedia-dev \
  libpam0g-dev libqrencode-dev qml6-module-qtquick qml6-module-qtquick-window \
  qml6-module-qtquick-controls qml6-module-qtmultimedia
cmake -S shell -B shell/build
cmake --build shell/build -j
./shell/build/asahitv-shell
```

조작: 방향키 이동, Enter 실행, Esc 뒤로, Tab 포인터(Glass Cursor) 모드,
C 제어센터, M 전원 메뉴, H 홈.

## 리모컨 서버·앱

```bash
cd remote-server && pip install -r requirements.txt
python -m asahitv_remote.server   # ws://0.0.0.0:8765, unix /run/asahitv/remote.sock
cd ../remote-app && npm install && npx expo start
```

자세한 프로토콜은 `docs/QR-PAIRING.md` 참고.

## ISO

`iso/scripts/build-iso.sh` 참고. 현재 스크립트는 Ubuntu 라이브 ISO 위에
Shell·리모컨 서버를 얹는 골격이며, 실제 부팅 ISO 이미지는 별도 빌드 환경에서
생성해야 합니다.

## 상태 (정직한 표기)

- Shell: 빌드·실행·방향키/마우스 입력 검증 완료 (Xvfb 스크린샷)
- Remote Server: 단위·통합 테스트 통과
- Remote App: 소스 완성, 실제 APK/IPA 빌드는 EAS/계정 필요
- ISO: 빌드 스크립트 골격, 부팅 검증된 이미지 아님
