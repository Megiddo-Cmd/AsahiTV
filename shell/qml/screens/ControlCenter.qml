import QtQuick
import AsahiTV
import "../components"

// Control Center — tvOS-style quick settings panel.
// Every toggle/slider calls the REAL system backend in SystemActions
// (pactl / nmcli / bluetoothctl / /sys/class/backlight), so the state shown
// here is the machine's actual state, re-read after each change.
// Open with: C key, gamepad Start, phone "control" key, or the top-right
// pill on the home screen.  Close with Esc/Back or Up from the top row.

Item {
    id: root
    signal closed()
    signal toastRequested(string message)
    signal openScreen(string name)
    signal powerRequested()

    // focus model: 0 = toggle grid, 1 = sliders row, 2 = action row
    property int zone: 0
    property int toggleIndex: 0
    property int sliderIndex: 0
    property int actionIndex: 0
    property int focusIndex: zone === 0 ? toggleIndex : (zone === 1 ? sliderIndex : actionIndex)
    property int focusCount: zone === 0 ? 6 : (zone === 1 ? 2 : 5)

    // live system state (re-read on open and after every change)
    property bool wifiOn: false
    property bool btOn: false
    property bool muted: false
    property int volume: -1
    property int brightness: -1

    function refreshState() {
        wifiOn = systemActions.wifiEnabled();
        btOn = systemActions.bluetoothEnabled();
        muted = systemActions.sinkMuted();
        volume = systemActions.volumePercent();
        brightness = systemActions.brightnessPercent();
    }
    Component.onCompleted: refreshState()
    onVisibleChanged: if (visible) refreshState()

    readonly property var toggles: [
        { id: "wifi",  label: "Wi-Fi",      glyph: "≋",  on: root.wifiOn },
        { id: "bt",    label: "Bluetooth",  glyph: "ᛒ",  on: root.btOn },
        { id: "mute",  label: "음소거",      glyph: "♪",  on: root.muted },
        { id: "airplane", label: "에어플레인", glyph: "✈", on: root.wifiOn && root.btOn ? false : (root.wifiOn || root.btOn ? false : true) },
        { id: "remote", label: "스마트폰 리모컨", glyph: "▣", on: remoteBridge.peerDevice.length > 0 },
        { id: "lock",  label: "잠금 화면",   glyph: "⚿",  on: false }
    ]

    readonly property var actions: [
        { id: "settings", label: "설정", glyph: "⚙" },
        { id: "pairing",  label: "리모컨 연결", glyph: "▣" },
        { id: "library",  label: "앱 라이브러리", glyph: "▦" },
        { id: "media",    label: "미디어 센터", glyph: "▶" },
        { id: "power",    label: "전원 메뉴", glyph: "⏻" }
    ]

    // ---------- dim backdrop ----------
    Rectangle {
        anchors.fill: parent
        color: "#8c000000"
        opacity: 0.85
        MouseArea { anchors.fill: parent; onClicked: root.closed() }
    }

    // ---------- panel ----------
    Rectangle {
        id: panel
        anchors.right: parent.right; anchors.rightMargin: 44 * Theme.scale
        anchors.top: parent.top; anchors.topMargin: 110 * Theme.scale
        width: 860 * Theme.scale
        height: 640 * Theme.scale
        radius: Theme.radiusCard
        color: "#d9111626"
        border.color: "#40ffffff"; border.width: 1
        clip: true

        // specular glass highlight
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#24ffffff" }
                GradientStop { position: 0.45; color: "#08ffffff" }
                GradientStop { position: 1.0; color: "#00ffffff" }
            }
        }

        Column {
            anchors.fill: parent; anchors.margins: 36 * Theme.scale
            spacing: 24 * Theme.scale

            // header: user + network summary
            Row {
                spacing: 18 * Theme.scale
                Rectangle {
                    width: 64 * Theme.scale; height: width; radius: width / 2
                    color: "#2997ff"
                    Text {
                        anchors.centerIn: parent
                        text: systemActions.userName().length ? systemActions.userName().charAt(0).toUpperCase() : "A"
                        font.pixelSize: Theme.headingSize; font.weight: Font.Bold; color: "#ffffff"
                    }
                }
                Column {
                    spacing: 2 * Theme.scale
                    Text {
                        text: systemActions.userName() + "@" + systemActions.hostName()
                        font.pixelSize: Theme.bodySize; font.weight: Font.Bold; color: "#ffffff"
                    }
                    Text {
                        text: "Wi-Fi " + (root.wifiOn ? "켜짐" : "꺼짐")
                              + " · Bluetooth " + (root.btOn ? "켜짐" : "꺼짐")
                              + " · " + systemActions.networkAddress()
                        font.pixelSize: Theme.captionSize; color: "#c7cede"
                    }
                }
            }

            // ---- toggle grid (zone 0): 3 columns x 2 rows ----
            Grid {
                id: toggleGrid
                columns: 3
                spacing: 16 * Theme.scale
                Repeater {
                    model: root.toggles.length
                    delegate: Rectangle {
                        id: tg
                        required property int index
                        property var modelData: root.toggles[index]
                        readonly property bool focused: root.zone === 0 && root.toggleIndex === index
                        width: 246 * Theme.scale; height: 104 * Theme.scale
                        radius: 24 * Theme.scale
                        color: modelData.on ? "#2997ff" : "#2b3348"
                        border.width: focused ? 3 : 1
                        border.color: focused ? "#ffffff" : "#33ffffff"
                        scale: focused ? 1.05 : 1.0
                        Behavior on scale { NumberAnimation { duration: Theme.animDuration(180); easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: 200 } }

                        Row {
                            anchors.left: parent.left; anchors.leftMargin: 18 * Theme.scale
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 14 * Theme.scale
                            Text {
                                text: tg.modelData.glyph
                                font.pixelSize: 40 * Theme.scale; font.weight: Font.Bold; color: "#ffffff"
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2 * Theme.scale
                                Text {
                                    text: tg.modelData.label
                                    font.pixelSize: Theme.captionSize; font.weight: Font.SemiBold; color: "#ffffff"
                                }
                                Text {
                                    text: tg.modelData.on ? "켜짐" : "꺼짐"
                                    font.pixelSize: Theme.smallSize; color: "#d6e4f5"
                                }
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onPressed: { root.zone = 0; root.toggleIndex = index; }
                            onClicked: { root.zone = 0; root.toggleIndex = index; root.activateToggle(index); }
                            onEntered: { root.zone = 0; root.toggleIndex = index; }
                        }
                    }
                }
            }

            // ---- sliders (zone 1): 볼륨 / 밝기 ----
            Column {
                spacing: 16 * Theme.scale
                width: parent.width

                Row {
                    spacing: 18 * Theme.scale
                    width: parent.width
                    Text { text: "볼륨"; font.pixelSize: Theme.captionSize; font.weight: Font.SemiBold; color: "#ffffff"; width: 90 * Theme.scale }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 200 * Theme.scale; height: 14 * Theme.scale; radius: height / 2
                        color: "#33ffffff"
                        Rectangle {
                            height: parent.height; radius: height / 2
                            width: parent.width * Math.max(0, Math.min(1, root.volume / 100))
                            color: root.zone === 1 && root.sliderIndex === 0 ? "#ffffff" : "#2997ff"
                            Behavior on width { NumberAnimation { duration: 160 } }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onPressed: { root.zone = 1; root.sliderIndex = 0; }
                            onPositionChanged: (m) => { if (pressed) root.setVolumeFromSlider(m.x / width); }
                        }
                    }
                    Text {
                        text: root.volume >= 0 ? root.volume + "%" : "—"
                        font.pixelSize: Theme.captionSize; color: "#c7cede"; width: 80 * Theme.scale
                    }
                }

                Row {
                    spacing: 18 * Theme.scale
                    width: parent.width
                    Text { text: "밝기"; font.pixelSize: Theme.captionSize; font.weight: Font.SemiBold; color: "#ffffff"; width: 90 * Theme.scale }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 200 * Theme.scale; height: 14 * Theme.scale; radius: height / 2
                        color: "#33ffffff"
                        Rectangle {
                            height: parent.height; radius: height / 2
                            width: parent.width * Math.max(0, Math.min(1, root.brightness / 100))
                            color: root.zone === 1 && root.sliderIndex === 1 ? "#ffffff" : "#ffd60a"
                            Behavior on width { NumberAnimation { duration: 160 } }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onPressed: { root.zone = 1; root.sliderIndex = 1; }
                            onPositionChanged: (m) => { if (pressed) root.setBrightnessFromSlider(m.x / width); }
                        }
                    }
                    Text {
                        text: root.brightness >= 0 ? root.brightness + "%" : "지원 안 함"
                        font.pixelSize: Theme.captionSize; color: "#c7cede"; width: 80 * Theme.scale
                    }
                }
            }

            // ---- quick actions (zone 2) ----
            Row {
                id: actionRow
                spacing: 14 * Theme.scale
                Repeater {
                    model: root.actions.length
                    delegate: Rectangle {
                        id: ac
                        required property int index
                        property var modelData: root.actions[index]
                        readonly property bool focused: root.zone === 2 && root.actionIndex === index
                        width: 146 * Theme.scale; height: 92 * Theme.scale
                        radius: 22 * Theme.scale
                        color: focused ? "#ffffff" : "#2b3348"
                        border.width: focused ? 3 : 1
                        border.color: focused ? "#2997ff" : "#33ffffff"
                        scale: focused ? 1.06 : 1.0
                        Behavior on scale { NumberAnimation { duration: Theme.animDuration(180); easing.type: Easing.OutCubic } }
                        Column {
                            anchors.centerIn: parent; spacing: 4 * Theme.scale
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: ac.modelData.glyph
                                font.pixelSize: 34 * Theme.scale; font.weight: Font.Bold
                                color: ac.focused ? "#0a0f1e" : "#ffffff"
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: ac.modelData.label
                                font.pixelSize: Theme.smallSize; font.weight: Font.SemiBold
                                color: ac.focused ? "#0a0f1e" : "#ffffff"
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onPressed: { root.zone = 2; root.actionIndex = index; }
                            onClicked: { root.zone = 2; root.actionIndex = index; root.activateAction(index); }
                            onEntered: { root.zone = 2; root.actionIndex = index; }
                        }
                    }
                }
            }

            Text {
                text: "방향키 이동 · Enter 실행/토글 · ←→ 슬라이더 조절 · Esc 닫기"
                font.pixelSize: Theme.smallSize; color: "#8e99b0"
            }
        }
    }

    // ---------- actions ----------
    function setVolumeFromSlider(frac) {
        var v = Math.round(Math.max(0, Math.min(1, frac)) * 100);
        systemActions.setVolumePercent(v);
        volume = v;
        muted = systemActions.sinkMuted();
    }
    function setBrightnessFromSlider(frac) {
        var v = Math.round(Math.max(0, Math.min(1, frac)) * 100);
        systemActions.setBrightnessPercent(v);
        brightness = systemActions.brightnessPercent();
    }

    function activateToggle(idx) {
        var id = toggles[idx].id;
        switch (id) {
        case "wifi":
            systemActions.setWifiEnabled(!wifiOn);
            toastRequested(wifiOn ? "Wi-Fi를 끕니다" : "Wi-Fi를 켭니다");
            break;
        case "bt":
            systemActions.setBluetoothEnabled(!btOn);
            toastRequested(btOn ? "Bluetooth를 끕니다" : "Bluetooth를 켭니다");
            break;
        case "mute":
            systemActions.setSinkMuted(!muted);
            toastRequested(muted ? "음소거 해제" : "음소거");
            break;
        case "airplane": {
            var target = !(wifiOn || btOn);
            systemActions.setWifiEnabled(target);
            systemActions.setBluetoothEnabled(target);
            toastRequested(target ? "에어플레인 모드 켬" : "에어플레인 모드 끔");
            break;
        }
        case "remote":
            closed();
            openScreen("pairing");
            return;
        case "lock":
            toastRequested("잠금 화면은 설정에서 활성화하세요");
            break;
        }
        // re-read real state shortly after the backend applies the change
        var t = refreshTimer;
        t.restart();
    }

    Timer {
        id: refreshTimer
        interval: 700; repeat: false; running: false
        onTriggered: root.refreshState()
    }

    function activateAction(idx) {
        var id = actions[idx].id;
        closed();
        if (id === "power") powerRequested();
        else openScreen(id);
    }

    function move(dir) {
        if (zone === 0) {
            if (dir === "left") toggleIndex = Math.max(0, toggleIndex - 1);
            else if (dir === "right") toggleIndex = Math.min(5, toggleIndex + 1);
            else if (dir === "down") {
                if (toggleIndex >= 3) zone = 1;
                else toggleIndex += 3;
            } else if (dir === "up") {
                if (toggleIndex < 3) closed();
                else toggleIndex -= 3;
            }
        } else if (zone === 1) {
            if (dir === "up") { if (sliderIndex === 0) { zone = 0; } else sliderIndex = 0; }
            else if (dir === "down") { if (sliderIndex === 1) zone = 2; else sliderIndex = 1; }
            else if (dir === "left" || dir === "right") {
                var delta = dir === "right" ? 5 : -5;
                if (sliderIndex === 0) setVolumeFromSlider(Math.max(0, (volume < 0 ? 0 : volume) + delta) / 100);
                else setBrightnessFromSlider(Math.max(0, (brightness < 0 ? 0 : brightness) + delta) / 100);
            }
        } else {
            if (dir === "left") actionIndex = Math.max(0, actionIndex - 1);
            else if (dir === "right") actionIndex = Math.min(4, actionIndex + 1);
            else if (dir === "up") zone = 1;
            else if (dir === "down") { /* bottom row */ }
        }
    }

    function activateFocused() {
        if (zone === 0) activateToggle(toggleIndex);
        else if (zone === 2) activateAction(actionIndex);
        // zone 1: Enter toggles mute for volume slider, nothing for brightness
        else if (sliderIndex === 0) activateToggle(2);
    }

    function goBack() { closed(); }
    function appendText(t) { }
}
