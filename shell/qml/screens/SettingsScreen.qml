import QtQuick
import AsahiTV
import "../components"

// Settings: display/audio/network/bluetooth/wallpaper/Glass Cursor/gamepad/
// apps/updates/system info/power. Items that need native dialogs or tools
// open the corresponding Ubuntu utility (real function, not a stub).
Item {
    id: root
    signal backRequested()
    signal toastRequested(string message)
    signal powerRequested()
    signal openPairing()

    property int focusIndex: list.currentIndex
    property int focusCount: model.length

    readonly property var model: [
        { t: "화면 (해상도 · 주사율)",            s: "디스플레이 설정 열기",        icon: "🖥",  act: "display" },
        { t: "오디오 출력",                       s: "사운드 설정 열기",            icon: "🔊",  act: "audio" },
        { t: "Wi-Fi · 네트워크",                  s: "네트워크 설정 열기",          icon: "📶",  act: "network" },
        { t: "Bluetooth",                         s: "Bluetooth 설정 열기",         icon: "ᛒ",   act: "bluetooth" },
        { t: "배경화면",                          s: "테마 변경 (다음 프리셋)",     icon: "🖼",  act: "wallpaper" },
        { t: "Glass Cursor 켜기/끄기",            s: "유리 커서 효과 토글",         icon: "✦",   act: "glass" },
        { t: "UI 효과 (애니메이션 속도)",          s: "부드럽게 / 즉시 토글",        icon: "✨",  act: "motion" },
        { t: "게임패드",                          s: "연결 상태 확인 · 다시 스캔",  icon: "🎮",  act: "gamepad" },
        { t: "스마트폰 리모컨 연결",              s: "QR 페어링 화면 열기",         icon: "▣",   act: "pairing" },
        { t: "앱 라이브러리 관리",                s: "설치된 앱 목록 열기",         icon: "▦",   act: "apps" },
        { t: "시스템 업데이트",                   s: "Ubuntu 패키지 업데이트 열기", icon: "⬆",   act: "update" },
        { t: "시스템 정보",                       s: "",                            icon: "ℹ",   act: "info" },
        { t: "파일 관리자",                       s: "파일 열기",                   icon: "📁",  act: "files" },
        { t: "터미널",                            s: "터미널 열기",                 icon: "⌨",   act: "terminal" },
        { t: "시스템 모니터",                     s: "CPU/메모리 확인",             icon: "📊",  act: "monitor" },
        { t: "종료 · 재시작 · 로그아웃",           s: "전원 메뉴 열기",              icon: "⏻",   act: "power" }
    ]

    function detailFor(item) {
        if (item.act === "wallpaper") return "프리셋 " + (Theme.wallpaperIndex + 1) + " / " + Theme.wallpapers.length;
        if (item.act === "glass") return Theme.glassCursorEnabled ? "켜짐" : "꺼짐";
        if (item.act === "motion") return Theme.reduceMotion ? "애니메이션 최소화" : "부드러운 애니메이션";
        if (item.act === "gamepad") return gamepad.connected ? gamepad.deviceName : "연결 없음 (USB/Bluetooth 페어링 후 재스캔)";
        if (item.act === "pairing") return remoteBridge.connected ? ("서버 연결됨" + (remoteBridge.peerDevice.length ? " · " + remoteBridge.peerDevice : "")) : "Remote Server 확인 중…";
        if (item.act === "info") return systemActions.systemInfo() + " · " + systemActions.userName() + "@" + systemActions.hostName() + " · IP " + systemActions.networkAddress();
        if (item.act === "apps") return appModel.count + "개 앱 설치됨";
        return item.s;
    }

    function activate(item) {
        switch (item.act) {
        case "display": systemActions.runCommand("gnome-control-center", ["display"]); break;
        case "audio": systemActions.runCommand("gnome-control-center", ["sound"]); break;
        case "network": systemActions.runCommand("gnome-control-center", ["network"]); break;
        case "bluetooth": systemActions.runCommand("gnome-control-center", ["bluetooth"]); break;
        case "wallpaper":
            Theme.wallpaperIndex = (Theme.wallpaperIndex + 1) % Theme.wallpapers.length;
            toastRequested("배경화면 프리셋 " + (Theme.wallpaperIndex + 1));
            break;
        case "glass":
            Theme.glassCursorEnabled = !Theme.glassCursorEnabled;
            toastRequested("Glass Cursor " + (Theme.glassCursorEnabled ? "켜짐" : "꺼짐"));
            break;
        case "motion":
            Theme.reduceMotion = !Theme.reduceMotion;
            toastRequested(Theme.reduceMotion ? "애니메이션 최소화" : "부드러운 애니메이션");
            break;
        case "gamepad":
            gamepad.rescan();
            toastRequested(gamepad.connected ? "게임패드: " + gamepad.deviceName : "게임패드를 찾지 못했습니다. 연결 후 다시 시도하세요.");
            break;
        case "pairing": openPairing(); break;
        case "apps": appModel.rescan(); toastRequested("앱 " + appModel.count + "개 (새로고침됨)"); break;
        case "update":
            systemActions.runCommand("gnome-software", ["--overview"]);
            toastRequested("업데이트 앱을 열었습니다");
            break;
        case "info": toastRequested(systemActions.systemInfo()); break;
        case "files": systemActions.openUrl("file:///home/" + systemActions.userName()); break;
        case "terminal": appModel.launchById("org.gnome.Terminal"); break;
        case "monitor": systemActions.runCommand("gnome-system-monitor", []); break;
        case "power": powerRequested(); break;
        }
    }

    Column {
        anchors.fill: parent
        anchors.margins: Theme.pagePadding
        spacing: 22 * Theme.scale
        Text { text: "설정"; font.pixelSize: Theme.titleSize; font.weight: Font.Bold; color: Theme.textPrimary }

        ListView {
            id: list
            width: parent.width
            height: parent.height - 120 * Theme.scale
            clip: true
            spacing: 12 * Theme.scale
            model: root.model
            currentIndex: 0
            boundsBehavior: Flickable.StopAtBounds
            delegate: Rectangle {
                width: list.width; height: 92 * Theme.scale; radius: Theme.radiusButton
                scale: ListView.isCurrentItem ? 1.03 : 1.0
                Behavior on scale { NumberAnimation { duration: Theme.animDuration(200); easing.type: Easing.OutCubic } }
                color: ListView.isCurrentItem ? "#ffffff" : "#12ffffff"
                border.color: "#24ffffff"; border.width: 1
                Behavior on color { ColorAnimation { duration: 160 } }
                Row {
                    anchors.fill: parent; anchors.margins: 20 * Theme.scale; spacing: 24 * Theme.scale
                    Text { anchors.verticalCenter: parent.verticalCenter; text: modelData.icon; font.pixelSize: Theme.headingSize }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        Text {
                            text: modelData.t
                            font.pixelSize: Theme.bodySize
                            font.weight: ListView.isCurrentItem ? Font.Bold : Font.Medium
                            color: ListView.isCurrentItem ? "#0a0f1e" : Theme.textPrimary
                        }
                        Text {
                            text: root.detailFor(modelData)
                            font.pixelSize: Theme.captionSize
                            color: ListView.isCurrentItem ? "#bb0a0f1e" : Theme.textTertiary
                            elide: Text.ElideRight; width: list.width - 260 * Theme.scale
                        }
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    hoverEnabled: true
                    onPressed: list.currentIndex = index
                    onClicked: root.activate(modelData)
                    onDoubleClicked: root.activate(modelData)
                }
            }
        }
    }
    function move(dir) {
        if (dir === "up") list.currentIndex = Math.max(0, list.currentIndex - 1);
        else if (dir === "down") list.currentIndex = Math.min(root.model.length - 1, list.currentIndex + 1);
        else if (dir === "left") list.currentIndex = Math.max(0, list.currentIndex - 5);
        else if (dir === "right") list.currentIndex = Math.min(root.model.length - 1, list.currentIndex + 5);
    }
    function activateFocused() { activate(root.model[list.currentIndex]); }
    function goBack() { backRequested(); }
    function appendText(t) { }
}
