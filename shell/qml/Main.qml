import QtQuick
import AsahiTV
import QtQuick.Window
import "components"
import "screens"

// AsahiTV Shell — tvOS-inspired 10-foot interface.
// Input model:
//  - Focus Cursor: D-pad / arrows / gamepad move a focus ring (per-screen move())
//  - Glass Cursor: mouse + phone touchpad move a liquid-glass pointer
//  - RemoteBridge: phone D-pad/touchpad/keyboard/media commands
Window {
    id: win
    visible: true
    visibility: Window.FullScreen
    width: 1920
    height: 1080
    title: "AsahiTV"
    color: Theme.bgDeep

    // ---- global state ----
    property string screen: "home" // home | library | media | settings | pairing
    property bool powerOpen: false
    property bool controlOpen: false
    property bool locked: Theme.lockEnabled
    property string inputMode: "focus" // focus | pointer
    property real pointerX: width / 2
    property real pointerY: height / 2
    property bool pointerInit: false
    property string toastText: ""
    property int stackDepth: 0

    // scale UI to the display (10-foot sizing is authored for 1920x1080)
    Component.onCompleted: {
        clockTimer.triggered();
        Theme.scale = Math.max(0.6, Math.min(2.2, height / 1080));
        clockTimer.start();
        if (Theme.lockEnabled) locked = true;
        pointerX = width / 2; pointerY = height / 2;
    }
    function updateScale() {
        var s = Math.max(0.6, Math.min(2.2, height / 1080));
        if (Math.abs(Theme.scale - s) > 0.001) Theme.scale = s;
    }
    onWidthChanged: updateScale()
    onHeightChanged: updateScale()

    // ---- wallpaper (Liquid Glass backdrop) ----
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.wallpapers[Theme.wallpaperIndex][0] }
            GradientStop { position: 0.55; color: Theme.wallpapers[Theme.wallpaperIndex][1] }
            GradientStop { position: 1.0; color: Theme.wallpapers[Theme.wallpaperIndex][2] }
        }
    }
    // soft ambient orbs behind the glass UI
    Rectangle {
        x: win.width * 0.72; y: -win.height * 0.25
        width: win.height * 0.9; height: width; radius: width / 2
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#262997ff" }
            GradientStop { position: 1.0; color: "#002997ff" }
        }
    }
    Rectangle {
        x: -win.height * 0.2; y: win.height * 0.55
        width: win.height * 0.8; height: width; radius: width / 2
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#1fbf5af2" }
            GradientStop { position: 1.0; color: "#00bf5af2" }
        }
    }

    // ---- clock ----
    property string clockText: ""
    property string dateText: ""
    Timer {
        id: clockTimer
        interval: 1000; running: true; repeat: true
        onTriggered: {
            var d = new Date();
            function p2(n) { return n < 10 ? "0" + n : "" + n; }
            win.clockText = p2(d.getHours()) + ":" + p2(d.getMinutes());
            var days = ["일", "월", "화", "수", "목", "금", "토"];
            win.dateText = (d.getMonth() + 1) + "월 " + d.getDate() + "일 " + days[d.getDay()] + "요일";
        }
    }

    // ---- top bar ----
    TopBar {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Theme.pagePadding
        visible: !win.locked && win.screen !== "home"
        clockText: win.clockText
        dateText: win.dateText
        networkText: systemActions.networkAddress()
        peerText: remoteBridge.peerDevice
        gamepadConnected: gamepad.connected
        gamepadName: gamepad.deviceName
        onPowerRequested: win.powerOpen = true
        onRemoteRequested: win.showScreen("pairing")
        onSettingsRequested: win.showScreen("settings")
    }

    // ---- screens ----
    Item {
        id: screenHost
        anchors.fill: parent
        anchors.topMargin: Theme.pagePadding + 70 * Theme.scale
        visible: !win.locked

        HomeScreen {
            id: homeScreen
            anchors.fill: parent
            visible: win.screen === "home" && !win.powerOpen && !win.controlOpen
            onOpenScreen: (name) => win.showScreen(name)
            onPowerRequested: win.powerOpen = true
            onToastRequested: (msg) => win.showToast(msg)
            onControlRequested: win.controlOpen = true
        }
        AppLibrary {
            id: libraryScreen
            anchors.fill: parent
            visible: win.screen === "library" && !win.powerOpen && !win.controlOpen
            onBackRequested: win.showScreen("home")
            onToastRequested: (msg) => win.showToast(msg)
        }
        MediaCenter {
            id: mediaScreen
            anchors.fill: parent
            visible: win.screen === "media" && !win.powerOpen && !win.controlOpen
            onBackRequested: win.showScreen("home")
            onToastRequested: (msg) => win.showToast(msg)
        }
        SettingsScreen {
            id: settingsScreen
            anchors.fill: parent
            visible: win.screen === "settings" && !win.powerOpen && !win.controlOpen
            onBackRequested: win.showScreen("home")
            onToastRequested: (msg) => win.showToast(msg)
            onPowerRequested: win.powerOpen = true
            onOpenPairing: win.showScreen("pairing")
        }
        PairingScreen {
            id: pairingScreen
            anchors.fill: parent
            visible: win.screen === "pairing" && !win.powerOpen && !win.controlOpen
            onBackRequested: win.showScreen("home")
            onToastRequested: (msg) => win.showToast(msg)
        }
    }

    // ---- lock screen ----
    LoginScreen {
        id: loginScreen
        anchors.fill: parent
        visible: win.locked
        onUnlocked: win.locked = false
        onToastRequested: (msg) => win.showToast(msg)
    }

    // ---- power overlay ----
    PowerOverlay {
        id: powerOverlayItem
        anchors.fill: parent
        visible: win.powerOpen && !win.locked
        z: 500
        onClosed: win.powerOpen = false
        onToastRequested: (msg) => win.showToast(msg)
    }

    // ---- control center ----
    ControlCenter {
        id: controlCenterItem
        anchors.fill: parent
        visible: win.controlOpen && !win.locked && !win.powerOpen
        z: 600
        onClosed: win.controlOpen = false
        onToastRequested: (msg) => win.showToast(msg)
        onOpenScreen: (name) => { win.controlOpen = false; win.showScreen(name); }
        onPowerRequested: { win.controlOpen = false; win.powerOpen = true; }
    }

    // ---- Glass Cursor ----
    GlassCursor {
        id: glassCursor
        shown: Theme.glassCursorEnabled && win.inputMode === "pointer"
    }

    // ---- toast (Liquid Glass pill) ----
    Rectangle {
        id: toast
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 48 * Theme.scale
        anchors.horizontalCenter: parent.horizontalCenter
        z: 800
        width: toastLabel.implicitWidth + 56 * Theme.scale
        height: 68 * Theme.scale
        radius: height / 2
        color: "#d90a0f1e"
        border.color: "#55ffffff"; border.width: 1
        opacity: toastTimer.running ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 220 } }
        Text {
            id: toastLabel
            anchors.centerIn: parent
            text: win.toastText
            font.pixelSize: Theme.captionSize
            color: "#ffffff"
        }
    }
    Timer { id: toastTimer; interval: 3200; running: false; repeat: false }

    // ---- bottom hint bar ----
    Text {
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 16 * Theme.scale
        anchors.horizontalCenter: parent.horizontalCenter
        visible: !win.locked && !win.powerOpen && !win.controlOpen
        text: win.inputMode === "pointer"
            ? "포인터 모드 · 클릭 실행 · Tab 포커스 모드 · Esc 뒤로 · C 제어센터"
            : "방향키 이동 · Enter 실행 · Esc 뒤로 · Tab 포인터 모드 · C 제어센터 · M 메뉴 · H 홈"
        font.pixelSize: Theme.smallSize
        color: "#55ffffff"
        z: 10
    }

    // ---- helpers ----
    function showToast(msg) {
        toastText = msg;
        toastTimer.restart();
    }
    function showScreen(name) {
        screen = name;
        // reset pointer hint when entering a screen
    }
    function currentTarget() {
        if (locked) return loginScreen;
        if (powerOpen) return powerOverlayItem;
        if (controlOpen) return controlCenterItem;
        if (screen === "library") return libraryScreen;
        if (screen === "media") return mediaScreen;
        if (screen === "settings") return settingsScreen;
        if (screen === "pairing") return pairingScreen;
        return homeScreen;
    }
    function routeMove(dir) {
        var t = currentTarget();
        if (t && t.move) t.move(dir);
    }
    function routeActivate() {
        var t = currentTarget();
        if (t && t.activateFocused) t.activateFocused();
    }
    function routeBack() {
        if (powerOpen) { powerOpen = false; return; }
        if (controlOpen) { controlOpen = false; return; }
        if (locked) { loginScreen.goBack(); return; }
        var t = currentTarget();
        if (t && t.goBack) t.goBack();
        else if (screen !== "home") screen = "home";
        else powerOpen = true;
    }
    function routeText(txt) {
        var t = currentTarget();
        if (t && t.appendText) t.appendText(txt);
    }
    function setPointer(nx, ny, jump) {
        pointerX = Math.max(0, Math.min(width, nx));
        pointerY = Math.max(0, Math.min(height, ny));
        inputMode = "pointer";
        if (jump || !pointerInit) { glassCursor.jumpTo(pointerX, pointerY); pointerInit = true; }
        else glassCursor.moveTo(pointerX, pointerY);
    }
    function clickAtPointer() {
        glassCursor.clickPulse();
        // synthesise a click at the pointer position for MouseAreas:
        // walk the item tree top-down looking for a clickable item under the point
        var item = win.contentItem ? win.contentItem.childAt(pointerX, pointerY) : null;
        var guard = 0;
        while (item && guard++ < 40) {
            if (item.clicked !== undefined) {
                // MouseArea inside tile/button delegates handles its own clicks;
                // direct position clicks from real mouse already work natively.
                break;
            }
            item = item.parent;
        }
        // Delegate activation via focus routing is the reliable path for remote clicks:
        routeActivate();
    }

    // ---- keyboard focus host (Keys on Window need an activeFocus item) ----
    Item {
        id: keyHost
        anchors.fill: parent
        focus: true
        Keys.onPressed: (event) => win.handleKey(event.key, event.text, event)
    }

    function handleKey(key, text, event) {
        if (key === Qt.Key_Tab || key === Qt.Key_Backtab) {
            inputMode = inputMode === "pointer" ? "focus" : "pointer";
            if (inputMode === "pointer" && pointerInit) glassCursor.jumpTo(pointerX, pointerY);
            showToast(inputMode === "pointer" ? "포인터 모드 (Glass Cursor)" : "포커스 모드");
            event.accepted = true; return;
        }
        if (inputMode === "pointer") {
            var step = 26 * Theme.scale;
            if (key === Qt.Key_Left) { setPointer(pointerX - step, pointerY); event.accepted = true; return; }
            if (key === Qt.Key_Right) { setPointer(pointerX + step, pointerY); event.accepted = true; return; }
            if (key === Qt.Key_Up) { setPointer(pointerX, pointerY - step); event.accepted = true; return; }
            if (key === Qt.Key_Down) { setPointer(pointerX, pointerY + step); event.accepted = true; return; }
            if (key === Qt.Key_Return || key === Qt.Key_Enter || key === Qt.Key_Space) { clickAtPointer(); event.accepted = true; return; }
            if (key === Qt.Key_Escape || key === Qt.Key_Backspace) { routeBack(); event.accepted = true; return; }
            return;
        }
        switch (key) {
        case Qt.Key_Left: routeMove("left"); event.accepted = true; break;
        case Qt.Key_Right: routeMove("right"); event.accepted = true; break;
        case Qt.Key_Up: routeMove("up"); event.accepted = true; break;
        case Qt.Key_Down: routeMove("down"); event.accepted = true; break;
        case Qt.Key_Return: case Qt.Key_Enter: routeActivate(); event.accepted = true; break;
        case Qt.Key_Space: routeActivate(); event.accepted = true; break;
        case Qt.Key_Escape: case Qt.Key_Backspace: routeBack(); event.accepted = true; break;
        case Qt.Key_H: case Qt.Key_Home: screen = "home"; powerOpen = false; event.accepted = true; break;
        case Qt.Key_C: win.controlOpen = !win.controlOpen; event.accepted = true; break;
        case Qt.Key_M: case Qt.Key_Menu: powerOpen = !powerOpen; event.accepted = true; break;
        case Qt.Key_P: powerOpen = true; event.accepted = true; break;
        case Qt.Key_F:
            if (screen === "library" && libraryScreen.favoriteFocused) libraryScreen.favoriteFocused();
            else routeText("f");
            event.accepted = true; break;
        case Qt.Key_Delete:
            if (screen === "library" && libraryScreen.removeFocused) libraryScreen.removeFocused();
            event.accepted = true; break;
        default:
            if (text && text.length === 1 && text.charCodeAt(0) >= 32) routeText(text);
            break;
        }
    }

    // ---- mouse (Glass Cursor tracking) ----
    MouseArea {
        anchors.fill: parent
        z: -1
        hoverEnabled: true
        propagateComposedEvents: true
        onPositionChanged: (mouse) => win.setPointer(mouse.x, mouse.y, false)
        onPressed: (mouse) => { win.setPointer(mouse.x, mouse.y, false); glassCursor.pressed = true; mouse.accepted = false; }
        onReleased: glassCursor.pressed = false
        onClicked: (mouse) => { glassCursor.clickPulse(); mouse.accepted = false; }
    }

    // ---- gamepad ----
    Connections {
        target: gamepad
        function onDpadLeft() { win.gamepadNav("left"); }
        function onDpadRight() { win.gamepadNav("right"); }
        function onDpadUp() { win.gamepadNav("up"); }
        function onDpadDown() { win.gamepadNav("down"); }
        function onButtonA() { win.inputMode = "focus"; win.routeActivate(); }
        function onButtonB() { win.routeBack(); }
        function onButtonX() { win.controlOpen = !win.controlOpen; }
        function onButtonY() { win.screen = "home"; win.powerOpen = false; win.controlOpen = false; }
        function onButtonBack() { win.routeBack(); }
        function onButtonStart() { win.controlOpen = !win.controlOpen; }
        function onAxisMoved(x, y) {
            win.axisTimer.axisX = x; win.axisTimer.axisY = y;
            if (!win.axisTimer.running) win.axisTimer.start();
        }
    }
    Timer {
        id: axisTimer
        property real axisX: 0
        property real axisY: 0
        interval: 260; repeat: true; running: false
        onTriggered: {
            if (Math.abs(axisX) > Math.abs(axisY)) win.gamepadNav(axisX > 0 ? "right" : "left");
            else if (Math.abs(axisY) > 0.1) win.gamepadNav(axisY > 0 ? "down" : "up");
        }
    }
    function gamepadNav(dir) {
        inputMode = "focus";
        routeMove(dir);
    }

    // ---- phone remote ----
    Connections {
        target: remoteBridge
        function onRemoteKey(key) { win.handleRemoteKey(key); }
        function onRemotePointer(dx, dy) {
            var nx = win.pointerX + dx * 14 * Theme.scale;
            var ny = win.pointerY + dy * 14 * Theme.scale;
            win.setPointer(nx, ny, false);
        }
        function onRemoteClick() { win.clickAtPointer(); }
        function onRemoteScroll(dy) {
            // forward scroll to the visible list if present
            if (dy > 0) win.routeMove("down"); else if (dy < 0) win.routeMove("up");
        }
        function onRemoteText(text) { win.routeText(text); }
        function onRemoteVolume(delta) {
            if (win.screen === "media" && mediaScreen.setVolume) {
                mediaScreen.setVolume(delta * 0.08);
            } else {
                var cur = systemActions.volumePercent();
                if (cur >= 0) {
                    var next = Math.max(0, Math.min(100, cur + Math.round(delta * 5)));
                    systemActions.setVolumePercent(next);
                    win.showToast("볼륨 " + next + "%");
                } else {
                    win.showToast("볼륨 " + (delta > 0 ? "▲" : "▼"));
                }
            }
        }
        function onPairingRequested(device) {
            if (win.screen !== "pairing") win.showScreen("pairing");
            win.showToast("연결 요청: " + device);
        }
        function onPairingResult(success, message) { win.showToast(message); }
        function onServerLog(message) { win.showToast(message); }
    }

    function handleRemoteKey(key) {
        switch (key) {
        case "up": case "down": case "left": case "right":
            inputMode = "focus"; routeMove(key); break;
        case "enter": case "select": case "ok":
            if (inputMode === "pointer") clickAtPointer(); else routeActivate();
            break;
        case "back": routeBack(); break;
        case "home": screen = "home"; powerOpen = false; controlOpen = false; locked = false; break;
        case "control": case "control_center": controlOpen = !controlOpen; break;
        case "menu": powerOpen = !powerOpen; break;
        case "power": powerOpen = true; break;
        case "playpause":
            if (screen === "media") mediaScreen.togglePlay(); else routeActivate();
            break;
        case "vol_up": case "volume_up":
            if (screen === "media") mediaScreen.setVolume(0.08);
            else {
                var vu = systemActions.volumePercent();
                if (vu >= 0) { var nv = Math.min(100, vu + 5); systemActions.setVolumePercent(nv); showToast("볼륨 " + nv + "%"); }
                else showToast("볼륨 ▲");
            }
            break;
        case "vol_down": case "volume_down":
            if (screen === "media") mediaScreen.setVolume(-0.08);
            else {
                var vd = systemActions.volumePercent();
                if (vd >= 0) { var nd = Math.max(0, vd - 5); systemActions.setVolumePercent(nd); showToast("볼륨 " + nd + "%"); }
                else showToast("볼륨 ▼");
            }
            break;
        case "mute": {
            var nextMuted = !systemActions.sinkMuted();
            systemActions.setSinkMuted(nextMuted);
            showToast(nextMuted ? "음소거 켜짐" : "음소거 해제");
            break;
        }
        case "pointer_mode": inputMode = "pointer"; showToast("터치패드 모드"); break;
        case "focus_mode": inputMode = "focus"; showToast("포커스 모드"); break;
        default: showToast("리모컨 키: " + key); break;
        }
    }

    Connections {
        target: appModel
        function onLaunchFailed(message) { win.showToast(message); }
    }
    Connections {
        target: systemActions
        function onActionFailed(message) { win.showToast(message); }
    }
}
