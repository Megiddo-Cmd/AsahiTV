import QtQuick
import AsahiTV

// Large 10-foot button with tvOS focus expansion.
Item {
    id: root
    property string label: ""
    property string icon: ""
    property bool focused: false
    property bool destructive: false
    property bool enabledState: true
    signal activated()
    implicitWidth: btnLabel.implicitWidth + 64 * Theme.scale + (root.icon ? 44 * Theme.scale : 0)
    implicitHeight: 84 * Theme.scale

    Rectangle {
        id: body
        anchors.fill: parent
        radius: Theme.radiusButton
        scale: root.focused ? 1.06 : 1.0
        Behavior on scale { NumberAnimation { duration: Theme.animDuration(200); easing.type: Easing.OutCubic } }
        color: root.focused ? (root.destructive ? "#ff453a" : "#ffffff") : "#14ffffff"
        border.width: root.focused ? 0 : 1
        border.color: "#2bffffff"
        Behavior on color { ColorAnimation { duration: 180 } }

        Row {
            anchors.centerIn: parent
            spacing: 14 * Theme.scale
            Text {
                visible: root.icon.length > 0
                text: root.icon
                font.pixelSize: Theme.bodySize
                color: root.focused ? (root.destructive ? "#ffffff" : "#0a0f1e") : Theme.textPrimary
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                id: btnLabel
                text: root.label
                font.pixelSize: Theme.bodySize
                font.weight: root.focused ? Font.Bold : Font.Medium
                color: root.focused ? (root.destructive ? "#ffffff" : "#0a0f1e") : Theme.textPrimary
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }
    MouseArea {
        anchors.fill: parent
        enabled: root.enabledState
        cursorShape: Qt.PointingHandCursor
        hoverEnabled: true
        onPressed: root.focused = true
        onClicked: root.activated()
    }
    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Enter || event.key === Qt.Key_Return || event.key === Qt.Key_Space) { root.activated(); event.accepted = true; }
    }
}
