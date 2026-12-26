import QtQuick
import AsahiTV

// Glass Cursor: AsahiTV's pointer. A translucent liquid-glass orb that
// trails the real pointer with easing, grows near focusable targets and
// squashes on click — the pointer analogue of tvOS's focus expansion.
// The root item's x/y are driven by Main.qml (mouse or remote touchpad);
// Behaviors give the smooth acceleration/deceleration.
Item {
    id: root
    width: 54 * Theme.scale
    height: width
    z: 900

    property bool shown: false
    property real hoverScale: 1.0
    property bool pressed: false

    opacity: shown && Theme.glassCursorEnabled ? 1.0 : 0.0
    Behavior on opacity { NumberAnimation { duration: Theme.animDuration(160) } }

    Behavior on x { NumberAnimation { duration: Theme.animDuration(170); easing.type: Easing.OutCubic } }
    Behavior on y { NumberAnimation { duration: Theme.animDuration(170); easing.type: Easing.OutCubic } }

    // soft glow halo
    Rectangle {
        anchors.centerIn: parent
        width: parent.width * 2.1
        height: width
        radius: width / 2
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#227db9ff" }
            GradientStop { position: 0.55; color: "#107db9ff" }
            GradientStop { position: 1.0; color: "#007db9ff" }
        }
        opacity: root.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 200 } }
    }

    // glass body
    Rectangle {
        id: body
        anchors.centerIn: parent
        width: parent.width
        height: parent.height
        radius: width / 2
        scale: (root.pressed ? 0.80 : 1.0) * root.hoverScale
        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack; easing.overshoot: 2.2 } }

        gradient: Gradient {
            GradientStop { position: 0.0; color: "#2effffff" }
            GradientStop { position: 0.45; color: "#14ffffff" }
            GradientStop { position: 1.0; color: "#08ffffff" }
        }
        border.width: 1.4
        border.color: "#66ffffff"

        // specular highlight (Liquid Glass cue)
        Rectangle {
            x: parent.width * 0.16; y: parent.height * 0.10
            width: parent.width * 0.42; height: parent.height * 0.22
            radius: height / 2
            rotation: -18
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "#00ffffff" }
                GradientStop { position: 0.5; color: "#55ffffff" }
                GradientStop { position: 1.0; color: "#00ffffff" }
            }
        }
        // centre dot
        Rectangle {
            anchors.centerIn: parent
            width: 6 * Theme.scale; height: width; radius: width / 2
            color: "#ccffffff"
        }
    }

    function moveTo(nx, ny) {
        // centre the orb on the logical pointer position
        x = nx - width / 2;
        y = ny - height / 2;
        shown = true;
    }
    function jumpTo(nx, ny) {
        // first appearance: no trailing animation
        x = nx - width / 2;
        y = ny - height / 2;
        shown = true;
    }
    function clickPulse() {
        pressed = true;
        clickTimer.restart();
    }
    Timer {
        id: clickTimer
        interval: 130
        onTriggered: root.pressed = false
    }
}
