import QtQuick
import AsahiTV
import QtMultimedia
import "../components"

// Media Center: local library (~/Videos, ~/Music, ~/Pictures, /media, /run/media)
// with video/audio playback via QtMultimedia, image viewing, transport controls.
Item {
    id: root
    signal backRequested()
    signal toastRequested(string message)

    property int zone: 0 // 0 list, 1 transport
    property int transportIndex: 0
    property string kindFilter: "all"
    property int focusIndex: list.currentIndex
    property int focusCount: mediaModel.count

    readonly property var filters: ["전체", "영상", "음악", "사진"]
    readonly property var filterKeys: ["all", "video", "audio", "image"]
    property int filterIndex: 0

    Column {
        anchors.fill: parent
        anchors.margins: Theme.pagePadding
        spacing: 22 * Theme.scale

        Row {
            spacing: 24 * Theme.scale
            Text { text: "미디어 센터"; font.pixelSize: Theme.titleSize; font.weight: Font.Bold; color: Theme.textPrimary }
            Repeater {
                model: root.filters.length
                FocusButton {
                    label: root.filters[index]
                    focused: root.zone === 0 && root.filterIndex === index
                    onActivated: { root.filterIndex = index; root.kindFilter = root.filterKeys[index]; mediaModel.setKindFilter(root.kindFilter); list.currentIndex = 0; }
                }
            }
            FocusButton {
                label: "새로고침"
                focused: false
                onActivated: { mediaModel.rescan(); root.toastRequested("미디어 라이브러리를 새로고침했습니다 (" + mediaModel.count + "개)"); }
            }
        }

        Row {
            width: parent.width
            spacing: 28 * Theme.scale

            // ---- preview / player ----
            Rectangle {
                width: parent.parent.width * 0.56
                height: parent.parent.height - 210 * Theme.scale
                radius: Theme.radiusCard
                clip: true
                color: "#05070d"
                border.color: "#24ffffff"; border.width: 1

                Video {
                    id: videoOut
                    anchors.fill: parent
                    fillMode: VideoOutput.PreserveAspectFit
                    source: ""
                    onErrorChanged: if (error !== MediaPlayer.NoError) root.toastRequested("재생 오류: " + errorString)
                }
                Image {
                    id: photoOut
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectFit
                    visible: false
                    smooth: true
                }
                Text {
                    anchors.centerIn: parent
                    visible: player.source.toString().length === 0 && !photoOut.visible
                    text: mediaModel.count === 0 ? "미디어 파일이 없습니다\nUSB를 연결하거나 ~/Videos에 파일을 넣으세요" : "항목을 선택하고 Enter를 누르세요"
                    font.pixelSize: Theme.bodySize; color: Theme.textTertiary
                    horizontalAlignment: Text.AlignHCenter
                }
                // Liquid Glass transport overlay (tvOS player style)
                Rectangle {
                    visible: player.source.toString().length > 0 || photoOut.visible
                    anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                    anchors.margins: 22 * Theme.scale
                    height: 92 * Theme.scale; radius: 46 * Theme.scale
                    color: "#990a0f1e"; border.color: "#33ffffff"; border.width: 1
                    Row {
                        anchors.centerIn: parent
                        spacing: 30 * Theme.scale
                        Text { text: "⏮"; font.pixelSize: Theme.bodySize; color: "#ffffff"; MouseArea { anchors.fill: parent; onClicked: player.position = Math.max(0, player.position - 10000) } }
                        Text {
                            text: player.playbackState === MediaPlayer.PlayingState ? "⏸" : "▶"
                            font.pixelSize: Theme.headingSize; font.weight: Font.Bold; color: "#ffffff"
                            MouseArea { anchors.fill: parent; onClicked: root.togglePlay() }
                        }
                        Text { text: "⏭"; font.pixelSize: Theme.bodySize; color: "#ffffff"; MouseArea { anchors.fill: parent; onClicked: player.position = Math.min(player.duration, player.position + 10000) } }
                        Text {
                            text: root.fmt(player.position) + " / " + root.fmt(player.duration)
                            font.pixelSize: Theme.captionSize; color: "#ccffffff"
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                    Rectangle {
                        anchors.left: parent.left; anchors.right: parent.right
                        anchors.bottom: parent.bottom; anchors.bottomMargin: 10 * Theme.scale
                        anchors.leftMargin: 26 * Theme.scale; anchors.rightMargin: 26 * Theme.scale
                        height: 6 * Theme.scale; radius: 3 * Theme.scale
                        color: "#2bffffff"
                        Rectangle {
                            width: player.duration > 0 ? parent.width * (player.position / player.duration) : 0
                            height: parent.height; radius: parent.radius; color: "#ffffff"
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: (mouse) => { if (player.duration > 0) player.position = player.duration * (mouse.x / width); }
                        }
                    }
                }
            }

            // ---- list ----
            ListView {
                id: list
                width: parent.parent.width * 0.40
                height: parent.parent.height - 210 * Theme.scale
                clip: true
                spacing: 12 * Theme.scale
                model: mediaModel
                currentIndex: 0
                boundsBehavior: Flickable.StopAtBounds
                delegate: Rectangle {
                    width: list.width; height: 88 * Theme.scale; radius: Theme.radiusButton
                    scale: ListView.isCurrentItem && root.zone === 0 ? 1.04 : 1.0
                    Behavior on scale { NumberAnimation { duration: Theme.animDuration(200); easing.type: Easing.OutCubic } }
                    color: ListView.isCurrentItem && root.zone === 0 ? "#ffffff" : "#12ffffff"
                    border.color: "#24ffffff"; border.width: 1
                    Behavior on color { ColorAnimation { duration: 160 } }
                    Row {
                        anchors.fill: parent; anchors.margins: 18 * Theme.scale; spacing: 18 * Theme.scale
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: model.kind === "video" ? "🎬" : model.kind === "audio" ? "🎵" : "🖼"
                            font.pixelSize: Theme.headingSize
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            Text {
                                text: model.title
                                font.pixelSize: Theme.bodySize
                                font.weight: ListView.isCurrentItem ? Font.Bold : Font.Medium
                                color: ListView.isCurrentItem ? "#0a0f1e" : Theme.textPrimary
                                elide: Text.ElideRight; width: list.width - 150 * Theme.scale
                            }
                            Text {
                                text: model.kind === "video" ? "영상" : model.kind === "audio" ? "음악" : "사진"
                                font.pixelSize: Theme.captionSize
                                color: ListView.isCurrentItem ? "#bb0a0f1e" : Theme.textTertiary
                            }
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        hoverEnabled: true
                        onPressed: { list.currentIndex = index; root.zone = 0; }
                        onClicked: root.playCurrent()
                        onDoubleClicked: root.playCurrent()
                    }
                }
            }
        }
    }

    MediaPlayer {
        id: player
        videoOutput: videoOut
        audioOutput: AudioOutput { id: audioOut; volume: 0.8 }
        onErrorOccurred: (err, msg) => { if (err !== MediaPlayer.NoError) root.toastRequested("재생 오류: " + msg); }
    }

    function fmt(ms) {
        if (!ms || ms < 0) return "0:00";
        var s = Math.floor(ms / 1000);
        var h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60), sec = s % 60;
        function p2(n) { return n < 10 ? "0" + n : "" + n; }
        return h > 0 ? h + ":" + p2(m) + ":" + p2(sec) : m + ":" + p2(sec);
    }
    function playCurrent() {
        if (mediaModel.count === 0) { toastRequested("재생할 항목이 없습니다"); return; }
        var kind = mediaModel.kindAt(list.currentIndex);
        var url = mediaModel.urlAt(list.currentIndex);
        if (kind === "image") {
            photoOut.source = url; photoOut.visible = true;
            player.stop(); player.source = "";
            toastRequested("사진: " + mediaModel.titleAt(list.currentIndex));
        } else {
            photoOut.visible = false; photoOut.source = "";
            player.source = url;
            player.play();
            toastRequested("재생 중: " + mediaModel.titleAt(list.currentIndex));
        }
        zone = 1; transportIndex = 1;
    }
    function togglePlay() {
        if (photoOut.visible) return;
        if (player.source.toString().length === 0) { playCurrent(); return; }
        if (player.playbackState === MediaPlayer.PlayingState) player.pause(); else player.play();
    }
    function seekBy(deltaMs) {
        if (player.duration > 0) player.position = Math.max(0, Math.min(player.duration, player.position + deltaMs));
    }
    function setVolume(delta) {
        var v = Math.max(0, Math.min(1, audioOut.volume + delta));
        audioOut.volume = v;
        toastRequested("볼륨 " + Math.round(v * 100) + "%");
    }
    function move(dir) {
        if (zone === 0) {
            if (dir === "up") {
                if (list.currentIndex > 0) list.currentIndex--;
                else { filterIndex = Math.max(0, filterIndex - 1); kindFilter = filterKeys[filterIndex]; mediaModel.setKindFilter(kindFilter); }
            } else if (dir === "down") list.currentIndex = Math.min(Math.max(0, mediaModel.count - 1), list.currentIndex + 1);
            else if (dir === "right") zone = 1;
            else if (dir === "left") { filterIndex = Math.max(0, filterIndex - 1); kindFilter = filterKeys[filterIndex]; mediaModel.setKindFilter(kindFilter); }
        } else {
            if (dir === "left") { transportIndex = Math.max(0, transportIndex - 1); }
            else if (dir === "right") { transportIndex = Math.min(3, transportIndex + 1); }
            else if (dir === "up") zone = 0;
            else if (dir === "down") seekBy(10000);
        }
    }
    function activateFocused() {
        if (zone === 0) playCurrent();
        else {
            if (transportIndex === 0) seekBy(-10000);
            else if (transportIndex === 1) togglePlay();
            else if (transportIndex === 2) seekBy(10000);
            else zone = 0;
        }
    }
    function goBack() {
        if (player.playbackState === MediaPlayer.PlayingState) player.pause();
        backRequested();
    }
    function appendText(t) { /* no text field */ }
}
