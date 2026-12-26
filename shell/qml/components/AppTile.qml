import QtQuick
import AsahiTV

// tvOS-style app tile: on focus it gently scales up, gains a deep soft
// shadow and its artwork parallaxes (focus engine behaviour).
Item {
    id: root
    property string appName: ""
    property string appId: ""
    property string iconName: ""
    property string genericName: ""
    property bool isFavorite: false
    property bool focused: false
    property int tileIndex: -1
    signal activated()
    signal favoriteToggled()
    signal removeRequested()

    width: Theme.tileSize
    height: Theme.tileSize + Theme.captionSize * 2 + 14

    Item {
        id: scaler
        anchors.fill: parent
        scale: root.focused ? 1.13 : 1.0
        Behavior on scale { NumberAnimation { duration: Theme.animDuration(240); easing.type: Easing.OutCubic } }

        Rectangle {
            id: tileBody
            x: 6; y: 6
            width: parent.width - 12
            height: Theme.tileSize - 12
            radius: Theme.radiusTile
            clip: true
            border.width: root.focused ? 3 : 1
            border.color: root.focused ? "#ffffff" : "#2bffffff"

            gradient: Gradient {
                GradientStop { position: 0.0; color: "#2b3a5c" }
                GradientStop { position: 0.55; color: "#16213c" }
                GradientStop { position: 1.0; color: "#0a1122" }
            }

            // artwork layer that parallaxes slightly on focus
            Item {
                anchors.fill: parent
                x: root.focused ? -8 * Theme.scale : 0
                y: root.focused ? -6 * Theme.scale : 0
                Behavior on x { NumberAnimation { duration: Theme.animDuration(260); easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: Theme.animDuration(260); easing.type: Easing.OutCubic } }

                Image {
                    anchors.centerIn: parent
                    width: parent.width * 0.52; height: width
                    source: root.iconName ? "image://icons/" + root.iconName : ""
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    visible: status === Image.Ready
                }
                Text {
                    anchors.centerIn: parent
                    visible: parent.children[0].status !== Image.Ready
                    text: root.appName ? root.appName.charAt(0).toUpperCase() : "?"
                    font.pixelSize: Theme.tileSize * 0.34
                    font.weight: Font.Bold
                    color: "#ffffff"
                }
            }

            // Liquid Glass specular sheen, stronger when focused
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                opacity: root.focused ? 0.55 : 0.18
                Behavior on opacity { NumberAnimation { duration: 200 } }
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#2effffff" }
                    GradientStop { position: 0.35; color: "#05ffffff" }
                    GradientStop { position: 1.0; color: "#00ffffff" }
                }
            }
        }

        // focus shadow
        Rectangle {
            z: -1
            x: tileBody.x + 4; y: tileBody.y + 16
            width: tileBody.width; height: tileBody.height
            radius: tileBody.radius
            color: "#000000"
            opacity: root.focused ? 0.55 : 0.22
            Behavior on opacity { NumberAnimation { duration: 240 } }
        }

        // favourite star (tvOS-like affordance, shown when focused/favourite)
        Text {
            visible: root.isFavorite
            anchors.right: tileBody.right
            anchors.top: tileBody.top
            anchors.rightMargin: 16; anchors.topMargin: 10
            text: "\u2605"
            font.pixelSize: Theme.captionSize
            color: "#ffd60a"
        }
    }

    Text {
        anchors.top: scaler.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width * 1.25
        horizontalAlignment: Text.AlignHCenter
        text: root.appName
        color: root.focused ? "#ffffff" : Theme.textSecondary
        font.pixelSize: root.focused ? Theme.bodySize : Theme.captionSize
        font.weight: root.focused ? Font.Bold : Font.Normal
        elide: Text.ElideRight
        Behavior on font.pixelSize { NumberAnimation { duration: Theme.animDuration(200) } }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: root.focused = true
        onClicked: root.activated()
        onDoubleClicked: root.activated()
    }
    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Enter || event.key === Qt.Key_Return) { root.activated(); event.accepted = true; }
        else if (event.key === Qt.Key_F) { root.favoriteToggled(); event.accepted = true; }
        else if (event.key === Qt.Key_Delete) { root.removeRequested(); event.accepted = true; }
    }
}
