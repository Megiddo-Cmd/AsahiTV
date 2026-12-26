import QtQuick
import AsahiTV
import "../components"

Item {
    id: root
    signal backRequested()
    signal toastRequested(string message)

    property string filterText: ""
    property var filtered: []
    property int focusIndex: list.currentIndex
    property int focusCount: filtered.length

    function rebuild() {
        var out = [];
        var f = filterText.trim().toLowerCase();
        for (var i = 0; i < appModel.count; i++) {
            var n = appModel.nameAt(i).toLowerCase();
            var g = appModel.genericAt(i).toLowerCase();
            if (f.length === 0 || n.indexOf(f) >= 0 || g.indexOf(f) >= 0) out.push(i);
        }
        filtered = out;
        if (list.currentIndex >= out.length) list.currentIndex = Math.max(0, out.length - 1);
    }
    Component.onCompleted: rebuild()
    Connections { target: appModel; function onCountChanged() { root.rebuild(); } onFavoritesChanged: { listRebuildTick++; } }
    property int listRebuildTick: 0

    Column {
        anchors.fill: parent
        anchors.margins: Theme.pagePadding
        spacing: 24 * Theme.scale

        Row {
            spacing: 24 * Theme.scale
            Text { text: "앱 라이브러리"; font.pixelSize: Theme.titleSize; font.weight: Font.Bold; color: Theme.textPrimary }
            Rectangle {
                width: Math.max(320 * Theme.scale, filterLabel.implicitWidth + 48); height: 64 * Theme.scale; radius: 32 * Theme.scale
                color: "#14ffffff"; border.color: "#2bffffff"; border.width: 1
                anchors.verticalCenter: parent.verticalCenter
                Text {
                    id: filterLabel
                    anchors.centerIn: parent
                    text: root.filterText.length ? root.filterText : "리모컨 키보드로 검색…"
                    font.pixelSize: Theme.bodySize
                    color: root.filterText.length ? Theme.textPrimary : Theme.textTertiary
                }
            }
            Text {
                text: root.filtered.length + "개 앱 · Enter 실행 · F 즐겨찾기 · Del 제거"
                font.pixelSize: Theme.captionSize; color: Theme.textTertiary
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        ListView {
            id: list
            width: parent.width
            height: parent.height - 110 * Theme.scale
            clip: true
            spacing: 14 * Theme.scale
            model: root.filtered
            currentIndex: 0
            boundsBehavior: Flickable.StopAtBounds
            delegate: Rectangle {
                id: rowItem
                required property int modelData
                property int appIdx: modelData
                width: list.width
                height: 104 * Theme.scale
                radius: Theme.radiusCard
                scale: ListView.isCurrentItem ? 1.03 : 1.0
                Behavior on scale { NumberAnimation { duration: Theme.animDuration(200); easing.type: Easing.OutCubic } }
                color: ListView.isCurrentItem ? "#ffffff" : "#12ffffff"
                border.color: ListView.isCurrentItem ? "#ffffff" : "#24ffffff"
                border.width: 1
                Behavior on color { ColorAnimation { duration: 160 } }

                Row {
                    anchors.fill: parent
                    anchors.margins: 22 * Theme.scale
                    spacing: 26 * Theme.scale
                    Image {
                        width: 64 * Theme.scale; height: width
                        anchors.verticalCenter: parent.verticalCenter
                        source: appModel.iconAt(rowItem.appIdx) ? "image://icons/" + appModel.iconAt(rowItem.appIdx) : ""
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4
                        Text {
                            text: appModel.nameAt(rowItem.appIdx)
                            font.pixelSize: Theme.bodySize
                            font.weight: ListView.isCurrentItem ? Font.Bold : Font.Medium
                            color: ListView.isCurrentItem ? "#0a0f1e" : Theme.textPrimary
                        }
                        Text {
                            text: (appModel.genericAt(rowItem.appIdx) || appModel.categoriesAt(rowItem.appIdx).split(";").join(" · "))
                            font.pixelSize: Theme.captionSize
                            color: ListView.isCurrentItem ? "#bb0a0f1e" : Theme.textTertiary
                        }
                    }
                    Item { width: parent.width - 400 * Theme.scale; height: 1 }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: appModel.isFavorite(rowItem.appIdx) ? "★" : "☆"
                        font.pixelSize: Theme.headingSize
                        color: ListView.isCurrentItem ? "#0a0f1e" : "#ffd60a"
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    hoverEnabled: true
                    onPressed: list.currentIndex = index
                    onClicked: appModel.launch(rowItem.appIdx)
                    onDoubleClicked: appModel.launch(rowItem.appIdx)
                }
            }
        }
    }

    function move(dir) {
        if (dir === "up") list.currentIndex = Math.max(0, list.currentIndex - 1);
        else if (dir === "down") list.currentIndex = Math.min(Math.max(0, filtered.length - 1), list.currentIndex + 1);
        else if (dir === "left") list.currentIndex = Math.max(0, list.currentIndex - 5);
        else if (dir === "right") list.currentIndex = Math.min(Math.max(0, filtered.length - 1), list.currentIndex + 5);
    }
    function activateFocused() {
        if (filtered.length > 0) appModel.launch(filtered[list.currentIndex]);
    }
    function goBack() { filterText = ""; backRequested(); }
    function appendText(t) {
        if (t === "\b" || t === "⌫") filterText = filterText.slice(0, -1);
        else if (t.length === 1) filterText += t;
        rebuild();
    }
    function favoriteFocused() {
        if (filtered.length > 0) { appModel.toggleFavorite(filtered[list.currentIndex]); listRebuildTick++; }
    }
    function removeFocused() {
        if (filtered.length > 0) {
            var idx = filtered[list.currentIndex];
            var nm = appModel.nameAt(idx);
            appModel.removeApp(idx);
            root.toastRequested("제거/숨김 처리됨: " + nm);
            rebuild();
        }
    }
}
