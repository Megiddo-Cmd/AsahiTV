import QtQuick
import AsahiTV
import "../components"

Item {
    id: root
    signal closed()
    signal toastRequested(string message)
    property int focusIndex: row.currentIndex
    property int focusCount: 4
    property int choice: 0

    Rectangle {
        anchors.fill: parent
        color: "#99000000"
        MouseArea { anchors.fill: parent; onClicked: root.closed() }
    }
    Rectangle {
        anchors.centerIn: parent
        width: 980 * Theme.scale; height: 430 * Theme.scale; radius: Theme.radiusCard
        color: "#ffffff"; border.color: "#55ffffff"; border.width: 1
        Column {
            anchors.fill: parent; anchors.margins: 40 * Theme.scale; spacing: 26 * Theme.scale
            Text { text: "종료하시겠습니까?"; font.pixelSize: Theme.headingSize; font.weight: Font.Bold; color: "#0a0f1e" }
            Row {
                id: row
                spacing: 18 * Theme.scale
                property int currentIndex: root.choice
                FocusButton { label: "취소"; focused: root.choice === 0; onActivated: root.closed() }
                FocusButton { label: "잠금 화면"; focused: root.choice === 1; onActivated: { root.toastRequested("잠금 화면은 로그인 설정에서 활성화하세요"); root.closed(); } }
                FocusButton { label: "재시작"; focused: root.choice === 2; onActivated: systemActions.reboot() }
                FocusButton { label: "종료"; destructive: true; focused: root.choice === 3; onActivated: systemActions.powerOff() }
            }
            Text {
                text: systemActions.userName() + "@" + systemActions.hostName() + " · " + systemActions.systemInfo()
                font.pixelSize: Theme.captionSize; color: "#990a0f1e"; wrapMode: Text.WordWrap; width: parent.width
            }
            Text {
                text: "로그아웃은 설정 → 시스템 또는 로그인 화면에서 가능합니다."
                font.pixelSize: Theme.captionSize; color: "#770a0f1e"
            }
        }
    }
    function move(dir) {
        if (dir === "left") choice = Math.max(0, choice - 1);
        else if (dir === "right") choice = Math.min(3, choice + 1);
    }
    function activateFocused() {
        if (choice === 0) closed();
        else if (choice === 1) { toastRequested("잠금 화면은 로그인 설정에서 활성화하세요"); closed(); }
        else if (choice === 2) systemActions.reboot();
        else systemActions.powerOff();
    }
    function goBack() { closed(); }
    function appendText(t) { }
}
