import QtQuick
import AsahiTV
import "../components"

// tvOS-style home screen (modelled on the real Apple TV home screen):
//  - full-bleed cinematic poster artwork fills the whole screen
//  - a translucent dock sits at the bottom with large app icons
//  - the focused app expands (focus engine) and its artwork takes over
//    the background with a slow parallax drift
//  - clock + profile pill in the top-right corner
//  - second dock row peeks in at the very bottom edge
//
// Dock layout (single row, horizontally scrollable when needed):
//   [favourite apps...] | 앱 라이브러리 · 미디어 센터 · 설정 · Steam · 리모컨 연결 · 종료
// Steam replaces the Arcade slot: it launches the Steam client when
// installed, otherwise opens the Steam store page in the default browser.
//
// Focus model (real D-pad interaction, not a static mock):
//   focusZone 0 = Dock row.  Left/Right moves the dock, Enter activates.
//   Down from the Dock opens the extra-apps row below it (focusZone 1):
//   the row slides/fades up while the poster backdrop, title and dock stay
//   exactly where they are.  Left/Right explores the extra apps,
//   Enter launches, Up returns focus to the Dock.
//   The same targets are clickable/hoverable with mouse + Glass Cursor,
//   and remote/gamepad D-pad keys route through the same move() path.
Item {
    id: root
    signal openScreen(string name)
    signal powerRequested()
    signal toastRequested(string message)
    signal controlRequested()

    property int focusZone: 0 // 0 = dock, 1 = extra-apps row below the dock
    property int actionIndex: 0
    property int dockIndex: dock.currentIndex
    property int focusIndex: dock.currentIndex
    property int focusCount: dockCount
    readonly property bool extraOpen: focusZone === 1
    readonly property bool extraHasApps: root.extraApps.length > 0

    readonly property int systemCount: 6
    readonly property int dockCount: root.dockApps.length + systemCount

    // Curated dock: favourites first, then most-used apps (here: the first
    // few installed apps so the dock stays short and scannable).  Everything
    // else lives in the extra-apps row below the dock (Down key).
    property var dockApps: []
    function rebuildDock() {
        var favs = [], rest = [];
        for (var i = 0; i < appModel.count; i++) {
            if (appModel.isFavorite(i)) favs.push(i); else rest.push(i);
        }
        dockApps = favs.concat(rest.slice(0, Math.max(0, 4 - favs.length)));
        if (dock.currentIndex >= dockCount) dock.currentIndex = Math.max(0, dockCount - 1);
        rebuildExtraApps();
    }

    // Extra-apps row: every installed/user-registered app that is NOT in the
    // dock.  Rebuilt dynamically whenever the app model changes, so apps the
    // user adds (e.g. a .desktop file in ~/.local/share/applications) appear
    // here without a restart.  The dock deliberately shows a curated subset
    // (favourites + most-used), so this row is the place for everything else;
    property var extraApps: []
    function rebuildExtraApps() {
        var keepSet = {};
        for (var k = 0; k < dockApps.length; k++) keepSet[dockApps[k]] = true;
        var extra = [];
        for (var j = 0; j < appModel.count; j++) {
            if (!keepSet[j]) extra.push(j);
        }
        extraApps = extra;
        if (extraRow.currentIndex >= extraApps.length)
            extraRow.currentIndex = Math.max(0, extraApps.length - 1);
    }
    Component.onCompleted: rebuildDock()
    Connections {
        target: appModel
        function onCountChanged() { root.rebuildDock(); }
        function onFavoritesChanged() { root.rebuildDock(); }
    }

    readonly property var focusedEntry: {
        if (root.extraOpen && root.extraApps.length > 0) {
            var ea = root.extraApps[Math.max(0, Math.min(root.extraApps.length - 1, extraRow.currentIndex))];
            return { kind: "app", appIndex: ea, appId: appModel.idAt(ea),
                     name: appModel.nameAt(ea), sub: appModel.genericAt(ea),
                     icon: appModel.iconAt(ea) };
        }
        var idx = dock.currentIndex;
        if (idx < root.dockApps.length) {
            var ai = root.dockApps[idx];
            return { kind: "app", appIndex: ai, appId: appModel.idAt(ai),
                     name: appModel.nameAt(ai), sub: appModel.genericAt(ai),
                     icon: appModel.iconAt(ai) };
        }
        var si = idx - root.dockApps.length;
        var sys = [
            { kind: "library", name: "앱 라이브러리", sub: "설치된 앱 전체 보기", icon: "" },
            { kind: "media",   name: "미디어 센터",   sub: "영상 · 음악 · 사진",  icon: "" },
            { kind: "settings", name: "설정",          sub: "시스템 설정",          icon: "" },
            { kind: "steam",   name: "Steam",          sub: "게임 라이브러리 열기", icon: "" },
            { kind: "pairing", name: "리모컨 연결",     sub: "스마트폰 QR 페어링",   icon: "" },
            { kind: "power",   name: "종료",            sub: "전원 메뉴",            icon: "" }
        ];
        var e = sys[Math.max(0, Math.min(sys.length - 1, si))];
        e.appIndex = -1; e.appId = "";
        return e;
    }

    // per-app accent pairs used for the generated poster backdrop
    readonly property var accents: [
        ["#1c2f5e", "#2997ff"], ["#3a145e", "#bf5af2"], ["#0b3d33", "#30d158"],
        ["#4a2408", "#ff9f0a"], ["#4a0e18", "#ff375f"], ["#123a5e", "#64d2ff"],
        ["#1b1b2f", "#171a21"], ["#5e1224", "#ff6482"]
    ]
    readonly property var accentPair: accents[Math.abs(root.extraOpen ? (100 + extraRow.currentIndex) : dock.currentIndex) % accents.length]
    readonly property var isSteamFocus: focusedEntry && focusedEntry.kind === "steam"

    // ---------- full-bleed poster backdrop ----------
    Item {
        anchors.fill: parent
        clip: true

        // Steam special backdrop (dark blue gradient + gear glyph)
        Rectangle {
            anchors.fill: parent
            visible: root.isSteamFocus
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#1b2838" }
                GradientStop { position: 0.55; color: "#2a475e" }
                GradientStop { position: 1.0; color: "#66c0f4" }
            }
            Text {
                anchors.right: parent.right; anchors.rightMargin: -40 * Theme.scale
                anchors.verticalCenter: parent.verticalCenter
                text: "⚙"
                font.pixelSize: 720 * Theme.scale
                color: "#14ffffff"
            }
            Text {
                x: 90 * Theme.scale; y: 300 * Theme.scale
                text: "STEAM"
                font.pixelSize: 130 * Theme.scale; font.weight: Font.Black; color: "#ffffff"
            }
            Text {
                x: 94 * Theme.scale; y: 300 * Theme.scale + 150 * Theme.scale
                text: "게임 라이브러리 · Big Picture"
                font.pixelSize: Theme.bodySize; color: "#c7d5e0"
            }
        }

        // generic cinematic backdrop: gradient + oversized artwork + vignette
        Rectangle {
            anchors.fill: parent
            visible: !root.isSteamFocus
            gradient: Gradient {
                GradientStop { position: 0.0; color: root.accentPair[0] }
                GradientStop { position: 1.0; color: root.accentPair[1] }
            }
            Image {
                id: backdropArt
                anchors.verticalCenter: parent.verticalCenter
                x: parent.width * 0.60 + (dock.currentIndex % 4) * 14 * Theme.scale
                width: 640 * Theme.scale; height: width
                source: root.focusedEntry && root.focusedEntry.icon ? "image://icons/" + root.focusedEntry.icon : ""
                fillMode: Image.PreserveAspectFit
                opacity: 0.55
                visible: status === Image.Ready
                Behavior on x { NumberAnimation { duration: Theme.animDuration(450); easing.type: Easing.OutCubic } }
            }
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * 1.2; height: width; radius: width / 2
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#10ffffff" }
                    GradientStop { position: 1.0; color: "#00ffffff" }
                }
            }
        }

        // bottom fade into the dock (like tvOS)
        Rectangle {
            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
            height: parent.height * 0.42
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#00000000" }
                GradientStop { position: 1.0; color: "#b3000000" }
            }
        }
        // top fade for clock legibility
        Rectangle {
            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
            height: 170 * Theme.scale
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#59000000" }
                GradientStop { position: 1.0; color: "#00000000" }
            }
        }
    }

    // ---------- title block (top-left, like poster title) ----------
    Column {
        x: 90 * Theme.scale
        y: 250 * Theme.scale
        spacing: 14 * Theme.scale
        width: parent.width * 0.55

        Text {
            text: root.focusedEntry ? root.focusedEntry.name : "AsahiTV"
            font.pixelSize: 92 * Theme.scale
            font.weight: Font.Bold
            color: "#ffffff"
        }
        Text {
            text: root.focusedEntry && root.focusedEntry.sub.length ? root.focusedEntry.sub : "Enter를 눌러 실행"
            font.pixelSize: Theme.bodySize
            color: "#e6ffffff"
        }
    }

    // ---------- clock + profile pill (top-right, like tvOS) ----------
    Rectangle {
        anchors.right: parent.right; anchors.rightMargin: 44 * Theme.scale
        anchors.top: parent.top; anchors.topMargin: 36 * Theme.scale
        width: clockRow.implicitWidth + 36 * Theme.scale
        height: 56 * Theme.scale
        radius: height / 2
        color: "#4d000000"
        border.color: "#26ffffff"; border.width: 1

        Row {
            id: clockRow
            anchors.centerIn: parent
            spacing: 12 * Theme.scale
            Text {
                id: clockText
                text: Qt.formatTime(new Date(), "h:mm AP")
                font.pixelSize: Theme.captionSize; font.weight: Font.SemiBold; color: "#ffffff"
                anchors.verticalCenter: parent.verticalCenter
            }
            Rectangle {
                width: 34 * Theme.scale; height: width; radius: width / 2
                color: "#33ffffff"; border.color: "#59ffffff"; border.width: 1
                anchors.verticalCenter: parent.verticalCenter
                Text {
                    anchors.centerIn: parent
                    text: (systemActions.userName().length ? systemActions.userName().charAt(0).toUpperCase() : "A")
                    font.pixelSize: Theme.smallSize; font.weight: Font.Bold; color: "#ffffff"
                }
            }
        }
        Timer {
            interval: 1000; running: true; repeat: true
            onTriggered: clockText.text = Qt.formatTime(new Date(), "h:mm AP")
        }
    }

    // ---------- control-center pill (left of the clock) ----------
    Rectangle {
        anchors.right: parent.right; anchors.rightMargin: 320 * Theme.scale
        anchors.top: parent.top; anchors.topMargin: 36 * Theme.scale
        width: 56 * Theme.scale; height: 56 * Theme.scale; radius: height / 2
        color: "#4d000000"
        border.color: "#26ffffff"; border.width: 1
        Text {
            anchors.centerIn: parent
            text: "☰"
            font.pixelSize: Theme.captionSize; font.weight: Font.Bold; color: "#ffffff"
        }
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.controlRequested()
        }
    }

    // ---------- bottom dock ----------
    Item {
        id: dockArea
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        // When the extra row opens, the whole dock block rides up smoothly so
        // the extra row appears BELOW it without covering the dock tiles.
        anchors.bottomMargin: root.extraOpen ? 150 * Theme.scale : 0
        Behavior on anchors.bottomMargin { NumberAnimation { duration: Theme.animDuration(420); easing.type: Easing.OutCubic } }
        height: 330 * Theme.scale

        // translucent glass dock bar
        Rectangle {
            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
            height: 236 * Theme.scale
            color: "#40000000"
            border.color: "#14ffffff"; border.width: 1
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#14ffffff" }
                    GradientStop { position: 1.0; color: "#00ffffff" }
                }
            }
        }

        ListView {
            id: dock
            anchors.left: parent.left; anchors.right: parent.right
            anchors.bottom: parent.bottom; anchors.bottomMargin: 26 * Theme.scale
            height: 280 * Theme.scale
            clip: true
            orientation: ListView.Horizontal
            spacing: 26 * Theme.scale
            leftMargin: 70 * Theme.scale; rightMargin: 70 * Theme.scale
            model: root.dockCount
            currentIndex: 0
            boundsBehavior: Flickable.StopAtBounds
            highlightMoveDuration: Theme.animDuration(240)

            delegate: Item {
                id: tile
                required property int index
                property var entry: {
                    if (index < root.dockApps.length) {
                        var ai = root.dockApps[index];
                        return { kind: "app", appIndex: ai, appId: appModel.idAt(ai),
                                 name: appModel.nameAt(ai), sub: appModel.genericAt(ai),
                                 icon: appModel.iconAt(ai) };
                    }
                    var si = index - root.dockApps.length;
                    var sys = [
                        { kind: "library", name: "앱 라이브러리", glyph: "▦", bg: "#8e8e93" },
                        { kind: "media",   name: "미디어 센터",   glyph: "▶", bg: "#30d158" },
                        { kind: "settings", name: "설정",          glyph: "⚙", bg: "#98989f" },
                        { kind: "steam",   name: "Steam",          glyph: "⚙", bg: "#171a21" },
                        { kind: "pairing", name: "리모컨 연결",     glyph: "▣", bg: "#0a84ff" },
                        { kind: "power",   name: "종료",            glyph: "⏻", bg: "#ff453a" }
                    ];
                    var e = sys[Math.max(0, Math.min(sys.length - 1, si))];
                    e.appIndex = -1; e.appId = ""; e.icon = "";
                    return e;
                }
                property bool isFocused: ListView.isCurrentItem && root.focusZone === 0
                property bool isSteam: entry.kind === "steam"

                // Wide poster tiles (16:9-ish, like Apple TV artwork):
                // the icon sits left, the app name sits on the tile itself.
                width: 340 * Theme.scale
                height: 192 * Theme.scale

                Item {
                    id: scaler
                    anchors.fill: parent
                    scale: tile.isFocused ? 1.22 : 1.0
                    transformOrigin: Item.Bottom
                    Behavior on scale { NumberAnimation { duration: Theme.animDuration(260); easing.type: Easing.OutCubic } }

                    Rectangle {
                        x: 6; y: 18
                        width: parent.width - 12; height: parent.height - 12
                        radius: 34 * Theme.scale
                        color: "#000000"
                        opacity: tile.isFocused ? 0.55 : 0.25
                        Behavior on opacity { NumberAnimation { duration: 240 } }
                    }

                    Rectangle {
                        id: body
                        anchors.fill: parent
                        anchors.margins: 6 * Theme.scale
                        radius: 34 * Theme.scale
                        clip: true
                        border.width: tile.isFocused ? 3 : 1
                        border.color: tile.isFocused ? "#ffffff" : "#33ffffff"
                        color: tile.isSteam ? "#171a21" : (tile.entry.kind === "app" ? "#23283d" : tile.entry.bg)

                        Image {
                            id: tileIcon
                            anchors.left: parent.left; anchors.leftMargin: 26 * Theme.scale
                            anchors.verticalCenter: parent.verticalCenter
                            width: 104 * Theme.scale; height: width
                            source: tile.entry.icon ? "image://icons/" + tile.entry.icon : ""
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            visible: status === Image.Ready
                        }
                        Text {
                            anchors.left: parent.left; anchors.leftMargin: 26 * Theme.scale
                            anchors.verticalCenter: parent.verticalCenter
                            visible: tile.entry.kind !== "app"
                            text: tile.entry.glyph || ""
                            font.pixelSize: tile.isSteam ? 72 * Theme.scale : 62 * Theme.scale
                            font.weight: Font.Bold
                            color: "#ffffff"
                        }
                        Text {
                            anchors.left: parent.left; anchors.leftMargin: 26 * Theme.scale
                            anchors.verticalCenter: parent.verticalCenter
                            visible: tile.entry.kind === "app" && !tileIcon.visible
                            text: tile.entry.name ? tile.entry.name.charAt(0).toUpperCase() : "?"
                            font.pixelSize: 62 * Theme.scale; font.weight: Font.Bold; color: "#ffffff"
                        }
                        // app name on the tile (right side of the wide poster)
                        Text {
                            anchors.left: parent.left; anchors.leftMargin: 150 * Theme.scale
                            anchors.right: parent.right; anchors.rightMargin: 16 * Theme.scale
                            anchors.verticalCenter: parent.verticalCenter
                            text: tile.entry.name || ""
                            font.pixelSize: tile.isFocused ? Theme.bodySize : Theme.captionSize
                            font.weight: tile.isFocused ? Font.Bold : Font.SemiBold
                            color: "#ffffff"
                            elide: Text.ElideRight
                            maximumLineCount: 1
                        }
                        Rectangle {
                            anchors.fill: parent
                            radius: parent.radius
                            opacity: tile.isFocused ? 0.6 : 0.22
                            Behavior on opacity { NumberAnimation { duration: 200 } }
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: "#38ffffff" }
                                GradientStop { position: 0.4; color: "#08ffffff" }
                                GradientStop { position: 1.0; color: "#00ffffff" }
                            }
                        }
                        Rectangle {
                            visible: tile.isSteam
                            anchors.left: parent.left; anchors.leftMargin: 26 * Theme.scale
                            anchors.verticalCenter: parent.verticalCenter
                            width: 104 * Theme.scale; height: width; radius: width / 2
                            color: "transparent"
                            border.color: "#66c0f4"; border.width: 5 * Theme.scale
                            opacity: 0.9
                        }
                    }
                }

                // caption under the wide tile (kept for unfocused scanning)
                Text {
                    anchors.top: scaler.bottom
                    anchors.topMargin: -6 * Theme.scale
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: tile.entry.name || ""
                    font.pixelSize: tile.isFocused ? Theme.bodySize : Theme.captionSize
                    font.weight: tile.isFocused ? Font.Bold : Font.Medium
                    color: tile.isFocused ? "#ffffff" : "#b3ffffff"
                    elide: Text.ElideRight
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    Behavior on font.pixelSize { NumberAnimation { duration: Theme.animDuration(200) } }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onPressed: { dock.currentIndex = index; root.focusZone = 0; }
                    onClicked: { dock.currentIndex = index; root.activateDock(index); }
                    onDoubleClicked: { dock.currentIndex = index; root.activateDock(index); }
                }
            }
        }

        // hint pill: tells the user the extra row exists (fades out once open)
        Rectangle {
            id: extraHint
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 2 * Theme.scale
            width: extraHintLabel.implicitWidth + 36 * Theme.scale
            height: 40 * Theme.scale
            radius: height / 2
            color: "#40000000"
            border.color: "#26ffffff"; border.width: 1
            opacity: root.extraOpen ? 0 : 0.9
            Behavior on opacity { NumberAnimation { duration: 240 } }
            Text {
                id: extraHintLabel
                anchors.centerIn: parent
                text: "▼ 아래 방향키 · 추가 앱"
                font.pixelSize: Theme.smallSize
                color: "#e6ffffff"
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.openExtra()
            }
        }
        // NOTE: extraPanel is intentionally NOT a child of dockArea.
    }

    // ---------- extra-apps panel (sibling of the dock, screen-bottom) ----------
    // Anchored to the screen bottom (not inside dockArea) so it can never
    // overlap the dock tiles: dockArea rides up by 150*scale while this
    // panel slides/fades in underneath it.  Backdrop/title/clock untouched.
    Item {
        id: extraPanel
        property real slideY: root.extraOpen ? 0 : 120 * Theme.scale
        Behavior on slideY { NumberAnimation { duration: Theme.animDuration(420); easing.type: Easing.OutCubic } }
        anchors.left: parent.left; anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 150 * Theme.scale
        clip: true
        opacity: root.extraOpen ? 1 : 0
        visible: opacity > 0.01
        transform: Translate { y: extraPanel.slideY }
        Behavior on opacity { NumberAnimation { duration: Theme.animDuration(320); easing.type: Easing.OutCubic } }

        Rectangle {
            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
            height: 128 * Theme.scale
            color: "#33000000"
            border.color: "#14ffffff"; border.width: 1
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#0dffffff" }
                    GradientStop { position: 1.0; color: "#00ffffff" }
                }
            }
        }

        ListView {
            id: extraRow
            anchors.left: parent.left; anchors.right: parent.right
            anchors.bottom: parent.bottom; anchors.bottomMargin: 8 * Theme.scale
            height: 132 * Theme.scale
            clip: true
            orientation: ListView.Horizontal
            spacing: 18 * Theme.scale
            leftMargin: 70 * Theme.scale; rightMargin: 70 * Theme.scale
            model: root.extraApps.length
            currentIndex: 0
            boundsBehavior: Flickable.StopAtBounds
            highlightMoveDuration: Theme.animDuration(240)

            delegate: Item {
                id: extraTile
                required property int index
                property var appIndex: root.extraApps[index]
                property string appName: appModel.nameAt(appIndex)
                property string appIcon: appModel.iconAt(appIndex)
                property bool isFocused: ListView.isCurrentItem && root.focusZone === 1

                // wide poster tile, same family as the dock
                width: 212 * Theme.scale
                height: 120 * Theme.scale

                Item {
                    id: extraScaler
                    anchors.fill: parent
                    scale: extraTile.isFocused ? 1.18 : 1.0
                    transformOrigin: Item.Bottom
                    Behavior on scale { NumberAnimation { duration: Theme.animDuration(260); easing.type: Easing.OutCubic } }

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 4 * Theme.scale
                        radius: 26 * Theme.scale
                        clip: true
                        border.width: extraTile.isFocused ? 3 : 1
                        border.color: extraTile.isFocused ? "#ffffff" : "#33ffffff"
                        color: "#23283d"
                        Behavior on border.color { ColorAnimation { duration: 200 } }

                        Image {
                            id: extraIcon
                            anchors.left: parent.left; anchors.leftMargin: 16 * Theme.scale
                            anchors.verticalCenter: parent.verticalCenter
                            width: 62 * Theme.scale; height: width
                            source: extraTile.appIcon ? "image://icons/" + extraTile.appIcon : ""
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            visible: status === Image.Ready
                        }
                        Text {
                            anchors.left: parent.left; anchors.leftMargin: 16 * Theme.scale
                            anchors.verticalCenter: parent.verticalCenter
                            visible: !extraIcon.visible
                            text: extraTile.appName ? extraTile.appName.charAt(0).toUpperCase() : "?"
                            font.pixelSize: 40 * Theme.scale; font.weight: Font.Bold; color: "#ffffff"
                        }
                        Text {
                            anchors.left: parent.left; anchors.leftMargin: 90 * Theme.scale
                            anchors.right: parent.right; anchors.rightMargin: 10 * Theme.scale
                            anchors.verticalCenter: parent.verticalCenter
                            text: extraTile.appName || ""
                            font.pixelSize: extraTile.isFocused ? Theme.bodySize : Theme.captionSize
                            font.weight: extraTile.isFocused ? Font.Bold : Font.SemiBold
                            color: "#ffffff"
                            elide: Text.ElideRight
                            maximumLineCount: 1
                            Behavior on font.pixelSize { NumberAnimation { duration: Theme.animDuration(200) } }
                        }
                        Rectangle {
                            anchors.fill: parent
                            radius: parent.radius
                            opacity: extraTile.isFocused ? 0.55 : 0.18
                            Behavior on opacity { NumberAnimation { duration: 200 } }
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: "#38ffffff" }
                                GradientStop { position: 0.4; color: "#08ffffff" }
                                GradientStop { position: 1.0; color: "#00ffffff" }
                            }
                        }
                    }
                }

                Text {
                    anchors.top: extraScaler.bottom
                    anchors.topMargin: 2 * Theme.scale
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: extraTile.appName || ""
                    font.pixelSize: extraTile.isFocused ? Theme.bodySize : Theme.captionSize
                    font.weight: extraTile.isFocused ? Font.Bold : Font.Medium
                    color: extraTile.isFocused ? "#ffffff" : "#b3ffffff"
                    elide: Text.ElideRight
                    width: parent.width * 1.3
                    horizontalAlignment: Text.AlignHCenter
                    Behavior on font.pixelSize { NumberAnimation { duration: Theme.animDuration(200) } }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onPressed: { extraRow.currentIndex = index; root.focusZone = 1; }
                    onClicked: { extraRow.currentIndex = index; root.focusZone = 1; root.activateExtra(index); }
                    onEntered: { extraRow.currentIndex = index; root.focusZone = 1; }
                }
            }
        }

        Text {
            anchors.centerIn: parent
            visible: !root.extraHasApps
            text: "추가 앱이 없습니다 — 앱 라이브러리에서 앱을 추가하세요"
            font.pixelSize: Theme.bodySize
            color: "#b3ffffff"
        }
    }

    // ---------- actions ----------
    function activateDock(idx) {
        var e = null;
        if (idx < dockApps.length) {
            e = { kind: "app", appId: appModel.idAt(dockApps[idx]) };
        } else {
            var kinds = ["library", "media", "settings", "steam", "pairing", "power"];
            e = { kind: kinds[Math.max(0, Math.min(5, idx - dockApps.length))] };
        }
        switch (e.kind) {
        case "app": appModel.launchById(e.appId); break;
        case "library": openScreen("library"); break;
        case "media": openScreen("media"); break;
        case "settings": openScreen("settings"); break;
        case "steam": launchSteam(); break;
        case "pairing": openScreen("pairing"); break;
        case "power": powerRequested(); break;
        }
    }

    // Steam (replaces Arcade): launch the installed Steam client if present,
    // otherwise open the Steam store in the default browser.
    function launchSteam() {
        systemActions.launchSteamClient();
        toastRequested("Steam을 실행합니다 (설치돼 있지 않으면 브라우저에서 store.steampowered.com을 여세요)");
    }

    // ----- extra-apps row -----
    function openExtra() {
        rebuildExtraApps();
        if (!root.extraHasApps) { toastRequested("추가 앱이 없습니다"); return; }
        // start from the dock's current app when possible, else the first extra
        var start = 0;
        var dockApp = dock.currentIndex < dockApps.length ? dockApps[dock.currentIndex] : -1;
        for (var i = 0; i < extraApps.length; i++) {
            if (extraApps[i] === dockApp) { start = i; break; }
        }
        extraRow.currentIndex = start;
        focusZone = 1;
    }
    function closeExtra() { focusZone = 0; }
    function activateExtra(idx) {
        if (idx < 0 || idx >= extraApps.length) return;
        var appId = appModel.idAt(extraApps[idx]);
        if (appId.length) appModel.launchById(appId);
    }

    function move(dir) {
        if (root.extraOpen) {
            if (dir === "left") extraRow.currentIndex = Math.max(0, extraRow.currentIndex - 1);
            else if (dir === "right") extraRow.currentIndex = Math.min(Math.max(0, extraApps.length - 1), extraRow.currentIndex + 1);
            else if (dir === "up") closeExtra();
            // "down" inside the extra row: stay put (already at the bottom row)
            return;
        }
        if (dir === "left") dock.currentIndex = Math.max(0, dock.currentIndex - 1);
        else if (dir === "right") dock.currentIndex = Math.min(Math.max(0, dockCount - 1), dock.currentIndex + 1);
        else if (dir === "down") openExtra();
        // "up" on the dock: nothing above the dock on the home screen
    }
    function activateFocused() {
        if (root.extraOpen) activateExtra(extraRow.currentIndex);
        else activateDock(dock.currentIndex);
    }
    function goBack() {
        if (root.extraOpen) { closeExtra(); return; }
        powerRequested();
    }
    function appendText(t) { }
}
