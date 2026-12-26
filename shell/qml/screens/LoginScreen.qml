import QtQuick
import AsahiTV
import "../components"

// TV-style lock/login: big avatar, PIN/password field driven by remote
// keyboard, PAM verification via SystemActions.
Item {
    id: root
    signal unlocked()
    signal toastRequested(string message)

    property string password: ""
    property bool checking: false
    property int focusIndex: 0
    property int focusCount: 2
    property int choice: 0 // 0 password field, 1 unlock button

    readonly property var userLabel: systemActions.userName().length ? systemActions.userName() : "사용자"

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.wallpapers[Theme.wallpaperIndex][0] }
            GradientStop { position: 0.6; color: Theme.wallpapers[Theme.wallpaperIndex][1] }
            GradientStop { position: 1.0; color: Theme.wallpapers[Theme.wallpaperIndex][2] }
        }
    }

    Column {
        anchors.centerIn: parent
        spacing: 26 * Theme.scale
        width: 640 * Theme.scale

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 150 * Theme.scale; height: width; radius: width / 2
            color: "#26ffffff"; border.color: "#66ffffff"; border.width: 2
            Text {
                anchors.centerIn: parent
                text: root.userLabel.charAt(0).toUpperCase()
                font.pixelSize: 64 * Theme.scale; font.weight: Font.Bold; color: "#ffffff"
            }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.userLabel
            font.pixelSize: Theme.headingSize; font.weight: Font.Bold; color: "#ffffff"
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.checking ? "확인 중…" : "비밀번호를 입력하세요 (리모컨 키보드 / 키보드)"
            font.pixelSize: Theme.captionSize; color: "#bbffffff"
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width; height: 84 * Theme.scale; radius: 42 * Theme.scale
            color: "#14ffffff"; border.color: root.choice === 0 ? "#ffffff" : "#44ffffff"; border.width: root.choice === 0 ? 3 : 1
            Text {
                anchors.centerIn: parent
                text: root.password.length ? "•".repeat(Math.min(24, root.password.length)) : "비밀번호"
                font.pixelSize: Theme.bodySize
                color: root.password.length ? "#ffffff" : "#88ffffff"
            }
            MouseArea { anchors.fill: parent; onClicked: root.choice = 0 }
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 18 * Theme.scale
            FocusButton {
                label: root.checking ? "확인 중…" : "잠금 해제"
                focused: root.choice === 1
                enabledState: !root.checking && root.password.length > 0
                onActivated: root.tryUnlock()
            }
            FocusButton {
                label: "취소"
                focused: false
                onActivated: { root.password = ""; root.choice = 0; }
            }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Enter: 다음 / 잠금 해제 · Esc: 지우기"
            font.pixelSize: Theme.smallSize; color: "#77ffffff"
        }
    }

    function tryUnlock() {
        if (checking || password.length === 0) return;
        checking = true;
        var ok = false;
        try { ok = systemActions.authenticateCurrentUser(password); } catch (e) { ok = false; }
        checking = false;
        if (ok) {
            password = "";
            toastRequested("로그인되었습니다");
            unlocked();
        } else {
            toastRequested("비밀번호가 올바르지 않습니다");
            password = "";
            choice = 0;
        }
    }
    function move(dir) {
        if (dir === "down" || dir === "right") choice = 1;
        else if (dir === "up" || dir === "left") choice = 0;
    }
    function activateFocused() {
        if (choice === 0) choice = 1;
        else tryUnlock();
    }
    function goBack() { password = ""; choice = 0; }
    function appendText(t) {
        if (t === "\b" || t === "⌫") password = password.slice(0, -1);
        else if (t === "\n" || t === "\r") { if (choice === 0) choice = 1; else tryUnlock(); }
        else if (t.length === 1) password += t;
    }
}
