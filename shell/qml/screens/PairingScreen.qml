import QtQuick
import AsahiTV
import "../components"

// QR pairing: request a one-time payload from the Remote Server, render it
// as a QR image, wait for the phone to scan, then approve on the TV.
Item {
    id: root
    signal backRequested()
    signal toastRequested(string message)

    property string payload: ""
    property string statusText: "QR 코드를 생성하는 중…"
    property bool awaitingApproval: false
    property string pendingDevice: ""
    property int focusIndex: awaitingApproval ? 1 : 0
    property int focusCount: awaitingApproval ? 2 : 1
    property int choice: 0 // 0 approve, 1 deny (when awaitingApproval)

    function refreshQr() {
        payload = remoteBridge.pairingPayload;
        if (payload.length > 0) {
            if (qrProvider.generate(payload)) {
                statusText = "스마트폰 AsahiTV Remote 앱으로 QR을 스캔하세요 (유효시간 제한)";
            } else {
                statusText = "QR 생성 실패 — 아래 주소/코드로 직접 연결하세요";
            }
        } else {
            statusText = remoteBridge.connected ? "페어링 코드 요청 중…" : "Remote Server에 연결 중…";
        }
    }

    Connections {
        target: remoteBridge
        function onPairingPayloadChanged() { root.refreshQr(); }
        function onConnectedChanged() { root.refreshQr(); }
        function onPairingRequested(device) {
            root.pendingDevice = device;
            root.awaitingApproval = true;
            root.choice = 0;
            root.statusText = "\"" + device + "\" 기기가 연결을 요청했습니다";
        }
        function onPairingResult(success, message) {
            root.awaitingApproval = false;
            root.pendingDevice = "";
            root.statusText = message;
            root.toastRequested(message);
            if (!success) root.refreshQr();
        }
    }
    Connections {
        target: qrProvider
        function onGenerationFailed(message) { root.statusText = message; }
    }

    Component.onCompleted: { remoteBridge.requestPairingPayload(); refreshQr(); }
    Timer {
        interval: 4000; running: root.payload.length === 0; repeat: true
        onTriggered: remoteBridge.requestPairingPayload()
    }

    Column {
        anchors.fill: parent
        anchors.margins: Theme.pagePadding
        spacing: 20 * Theme.scale
        Text { text: "스마트폰 리모컨 연결"; font.pixelSize: Theme.titleSize; font.weight: Font.Bold; color: Theme.textPrimary }
        Text { text: root.statusText; font.pixelSize: Theme.bodySize; color: Theme.textSecondary; width: parent.width; wrapMode: Text.WordWrap }

        Row {
            spacing: 48 * Theme.scale
            // QR card (Liquid Glass)
            Rectangle {
                width: 460 * Theme.scale; height: 460 * Theme.scale; radius: Theme.radiusCard
                color: "#ffffff"; border.color: "#ffffff"; border.width: 2
                scale: root.awaitingApproval ? 0.96 : 1.0
                Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                Image {
                    anchors.fill: parent; anchors.margins: 28 * Theme.scale
                    source: qrProvider.imageUrl
                    fillMode: Image.PreserveAspectFit
                    smooth: false
                    visible: status === Image.Ready
                }
                Text {
                    anchors.centerIn: parent
                    visible: qrProvider.imageUrl.toString().length === 0
                    text: "QR 대기 중…"
                    font.pixelSize: Theme.bodySize; color: "#0a0f1e"
                }
            }

            Column {
                spacing: 20 * Theme.scale
                width: 620 * Theme.scale

                Rectangle {
                    visible: root.payload.length > 0
                    width: parent.width; height: 120 * Theme.scale; radius: Theme.radiusCard
                    color: "#12ffffff"; border.color: "#2bffffff"; border.width: 1
                    Column {
                        anchors.fill: parent; anchors.margins: 22 * Theme.scale; spacing: 8
                        Text { text: "직접 입력 코드 (QR을 읽을 수 없을 때)"; font.pixelSize: Theme.captionSize; color: Theme.textTertiary }
                        Text {
                            text: root.payload
                            font.pixelSize: Theme.captionSize; font.family: "monospace"; color: Theme.textPrimary
                            wrapMode: Text.WrapAnywhere; width: parent.width
                        }
                    }
                }

                Text {
                    width: parent.width; wrapMode: Text.WordWrap
                    text: "1) TV와 스마트폰이 같은 Wi-Fi에 연결됐는지 확인하세요.\n2) 스마트폰에서 AsahiTV Remote 앱을 열고 QR 스캔을 누르세요.\n3) TV에 기기 이름이 표시되면 이 화면에서 허용하세요."
                    font.pixelSize: Theme.captionSize; color: Theme.textSecondary
                    lineHeight: 1.35
                }

                Row {
                    spacing: 18 * Theme.scale
                    FocusButton {
                        label: "새 QR 코드 받기"
                        focused: !root.awaitingApproval
                        onActivated: { remoteBridge.requestPairingPayload(); root.statusText = "새 코드 요청 중…"; }
                    }
                }

                // approval prompt
                Rectangle {
                    visible: root.awaitingApproval
                    width: parent.width; height: 150 * Theme.scale; radius: Theme.radiusCard
                    color: "#ffffff"; border.color: "#ffd60a"; border.width: 3
                    Column {
                        anchors.fill: parent; anchors.margins: 22 * Theme.scale; spacing: 12 * Theme.scale
                        Text {
                            text: "\"" + root.pendingDevice + "\" 연결 허용?"
                            font.pixelSize: Theme.bodySize; font.weight: Font.Bold; color: "#0a0f1e"
                        }
                        Row {
                            spacing: 16 * Theme.scale
                            FocusButton {
                                label: "허용"
                                focused: root.awaitingApproval && root.choice === 0
                                onActivated: remoteBridge.approvePairing()
                            }
                            FocusButton {
                                label: "거부"
                                destructive: true
                                focused: root.awaitingApproval && root.choice === 1
                                onActivated: remoteBridge.denyPairing()
                            }
                        }
                    }
                }
            }
        }
        Text {
            text: "연결 후에는 스마트폰이 방향키·터치패드·키보드 입력으로 TV를 조작할 수 있습니다. QR 코드는 일회용이며 사용 후 만료됩니다."
            font.pixelSize: Theme.captionSize; color: Theme.textTertiary
        }
    }

    function move(dir) {
        if (awaitingApproval) {
            if (dir === "left") choice = 0;
            else if (dir === "right") choice = 1;
        }
    }
    function activateFocused() {
        if (awaitingApproval) {
            if (choice === 0) remoteBridge.approvePairing(); else remoteBridge.denyPairing();
        } else {
            remoteBridge.requestPairingPayload();
            statusText = "새 코드 요청 중…";
        }
    }
    function goBack() { backRequested(); }
    function appendText(t) { }
}
