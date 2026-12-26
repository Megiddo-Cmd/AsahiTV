import QtQuick
import AsahiTV

Item {
    id: root
    property string clockText: ""
    property string dateText: ""
    property string networkText: ""
    property string peerText: ""
    property bool gamepadConnected: false
    property string gamepadName: ""
    signal powerRequested()
    signal remoteRequested()
    signal settingsRequested()

    height: 76 * Theme.scale

    Row {
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        spacing: 18 * Theme.scale
        Text { text: "AsahiTV"; font.pixelSize: Theme.headingSize; font.weight: Font.Bold; color: Theme.textPrimary }
        Text { text: root.dateText; font.pixelSize: Theme.captionSize; color: Theme.textTertiary; anchors.bottom: parent.bottom; anchors.bottomMargin: 6 }
    }

    Row {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 16 * Theme.scale

        Rectangle {
            visible: root.peerText.length > 0
            width: peerLabel.implicitWidth + 32; height: 44 * Theme.scale; radius: height/2
            color: "#3330d158"; border.color: "#8830d158"; border.width: 1
            Text { id: peerLabel; anchors.centerIn: parent; text: "\u25CF " + root.peerText; font.pixelSize: Theme.smallSize; color: "#a6f4c0" }
        }
        Rectangle {
            visible: root.gamepadConnected
            width: gpLabel.implicitWidth + 32; height: 44 * Theme.scale; radius: height/2
            color: "#14ffffff"; border.color: "#2bffffff"; border.width: 1
            Text { id: gpLabel; anchors.centerIn: parent; text: "\uD83C\uDFAE " + root.gamepadName; font.pixelSize: Theme.smallSize; color: Theme.textSecondary }
        }
        Text { text: root.networkText; font.pixelSize: Theme.captionSize; color: Theme.textTertiary; anchors.verticalCenter: parent.verticalCenter }
        Text { text: root.clockText; font.pixelSize: Theme.headingSize; font.weight: Font.SemiBold; color: Theme.textPrimary; anchors.verticalCenter: parent.verticalCenter }
    }
}
