# AsahiTV Remote (Android / iOS)

React Native + Expo + TypeScript 단일 코드베이스 리모컨 앱.

## 기능
- QR 스캔 페어링 (`asahitv://pair?host=&port=&code=&nonce=`) — 일회성 코드
- 방향키 / 확인 / 뒤로 / 홈 / 메뉴 / 재생·일시정지 / 볼륨
- 터치패드 모드 (포인터 이동·클릭·스크롤)
- 키보드 모드 (실시간 텍스트 입력)
- WebSocket 자동 재연결 + ping/pong, 진동 피드백

## 개발 실행
```bash
npm install
npx expo start
```

## 빌드
Android APK (EAS):
```bash
npm install -g eas-cli
eas login
npm run build:apk   # preview 프로파일 = APK
```

iOS IPA (EAS, Apple Developer 계정 필요):
```bash
npm run build:ipa
```
iOS는 코드 서명이 필요하므로 Apple ID/인증서 등록 후 EAS가 처리합니다.
로컬 Xcode 빌드도 가능합니다 (`npx expo run:ios`).

## 프로토콜
`../remote-server/README.md` 및 `../docs/QR-PAIRING.md` 참고.
