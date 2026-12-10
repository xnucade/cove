// Now Playing: a capsule in the top bar with the cover art and the track title, glowing with the
// cover's main colour. Click it for a card with the cover, a seek bar and the controls; middle-click
// plays or pauses. It folds away when nothing is playing. Media comes from Plasma's MPRIS model, so
// every player that shows in Plasma's own media controls works here too.
// Sizes and alphas: the capsule group in design/tokens.json (CoveTokens.js).
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.private.mpris as Mpris
import org.kde.kirigami as Kirigami
import "CoveTokens.js" as T

PlasmoidItem {
    id: root

    readonly property var player: mpris2Model.currentPlayer
    readonly property string track: player?.track ?? ""
    readonly property string artist: player?.artist ?? ""
    readonly property string album: player?.album ?? ""
    readonly property string artUrl: player?.artUrl ?? ""
    readonly property string identity: player?.identity ?? ""
    readonly property string playerIcon: player?.iconName ?? "media-playback-start"
    readonly property int status: player?.playbackStatus ?? Mpris.PlaybackStatus.Unknown
    readonly property bool playing: status === Mpris.PlaybackStatus.Playing
    readonly property bool active: !!player && (status > Mpris.PlaybackStatus.Stopped) && (track.length > 0 || identity.length > 0)
    readonly property real length: player?.length ?? 0          // microseconds
    readonly property real position: player?.position ?? 0      // microseconds
    readonly property bool canSeek: (player?.canSeek ?? false) && length > 0

    // The cover's main colour; the accent until a cover has been read.
    readonly property color glow: artColors.ready ? artColors.colour : Kirigami.Theme.highlightColor
    readonly property int animation: Kirigami.Units.longDuration

    function formatTime(us) {
        const s = Math.max(0, Math.floor(us / 1000000));
        const h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60), sec = s % 60;
        const mm = h > 0 ? String(m).padStart(2, "0") : String(m);
        return (h > 0 ? h + ":" : "") + mm + ":" + String(sec).padStart(2, "0");
    }

    Plasmoid.icon: playing ? "media-playback-playing-symbolic" : "media-playback-paused-symbolic"
    Plasmoid.status: active ? PlasmaCore.Types.ActiveStatus : PlasmaCore.Types.PassiveStatus
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: compactRepresentation
    toolTipMainText: track || identity
    toolTipSubText: artist
    toolTipTextFormat: Text.PlainText

    onExpandedChanged: if (expanded) player?.updatePosition()

    Mpris.Mpris2Model {
        id: mpris2Model
    }

    // Reads the cover once it has loaded (any URL the player gives, local or remote).
    Image {
        id: artProbe
        visible: false
        source: root.artUrl
        sourceSize: Qt.size(64, 64)
        asynchronous: true
        onStatusChanged: if (status === Image.Ready) artColors.update()
    }
    Kirigami.ImageColors {
        id: artColors
        source: artProbe
        readonly property bool ready: root.artUrl.length > 0 && artProbe.status === Image.Ready
        // The dominant colour, nudged so a near-black or near-white cover still gives a visible glow.
        readonly property color colour: Qt.hsla(dominant.hslHue, Math.max(dominant.hslSaturation, 0.35),
                                                Math.min(Math.max(dominant.hslLightness, 0.38), 0.62), 1)
    }

    // Keeps the seek bar moving while the card is open.
    Timer {
        interval: 1000
        repeat: true
        running: root.expanded && root.playing
        onTriggered: root.player?.updatePosition()
    }

    // ------------------------------------------------------------------ capsule (in the bar)
    compactRepresentation: Item {
        id: compact
        // The panel's layout owns this item's width, so the size is asked for through Layout.* and
        // animated on a separate property (binding to width would feed the layout its own result).
        property real shownWidth: root.active ? capsule.implicitWidth + Kirigami.Units.smallSpacing : 0

        Layout.minimumWidth: Math.ceil(shownWidth)
        Layout.preferredWidth: Math.ceil(shownWidth)
        Layout.maximumWidth: Math.ceil(shownWidth)
        Layout.fillHeight: true
        clip: true
        opacity: root.active ? 1 : 0
        Behavior on shownWidth { NumberAnimation { duration: root.animation; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: root.animation; easing.type: Easing.OutCubic } }

        Rectangle {
            id: capsule
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            height: Math.min(T.capsule.height, parent.height)
            radius: height / 2
            implicitWidth: row.implicitWidth + (height - T.capsule.art) + Kirigami.Units.largeSpacing
            width: implicitWidth
            color: Qt.alpha(Kirigami.Theme.textColor, T.capsule.fillAlpha + (mouse.containsMouse || root.expanded ? 0.06 : 0))
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.textColor, T.capsule.outlineAlpha)
            Behavior on color { ColorAnimation { duration: root.animation } }

            // The glow: the cover's colour pooled behind the art, fading out along the capsule.
            Rectangle {
                anchors.fill: parent
                anchors.margins: 1
                radius: height / 2
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Qt.alpha(root.glow, T.capsule.glowAlpha) }
                    GradientStop { position: 0.75; color: Qt.alpha(root.glow, 0) }
                }
            }

            RowLayout {
                id: row
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: (capsule.height - T.capsule.art) / 2
                spacing: Kirigami.Units.smallSpacing + 2

                Item {
                    Layout.preferredWidth: T.capsule.art
                    Layout.preferredHeight: T.capsule.art
                    Kirigami.ShadowedImage {
                        anchors.fill: parent
                        visible: root.artUrl.length > 0 && status === Image.Ready
                        source: root.artUrl
                        sourceSize: Qt.size(T.capsule.art * 2, T.capsule.art * 2)
                        fillMode: Image.PreserveAspectCrop
                        radius: T.capsule.art / 2
                    }
                    Kirigami.Icon {
                        anchors.fill: parent
                        visible: !(root.artUrl.length > 0)
                        source: root.playerIcon
                    }
                }

                PlasmaComponents3.Label {
                    Layout.maximumWidth: T.capsule.maxTitle
                    text: root.track || root.identity
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    maximumLineCount: 1
                }

                // Three small level bars: moving while playing, resting when paused.
                Row {
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 2
                    Repeater {
                        model: 3
                        Rectangle {
                            required property int index
                            width: 2
                            radius: 1
                            anchors.verticalCenter: parent.verticalCenter
                            color: Kirigami.Theme.textColor
                            opacity: 0.8
                            height: 4
                            SequentialAnimation on height {
                                running: root.playing && Kirigami.Units.longDuration > 1
                                loops: Animation.Infinite
                                alwaysRunToEnd: true
                                PauseAnimation { duration: index * 110 }
                                NumberAnimation { to: 10; duration: 260 + index * 70; easing.type: Easing.InOutSine }
                                NumberAnimation { to: 4; duration: 260 + index * 70; easing.type: Easing.InOutSine }
                            }
                        }
                    }
                }
            }
        }

        MouseArea {
            id: mouse
            anchors.fill: capsule
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            onClicked: mouse => {
                if (mouse.button === Qt.MiddleButton) {
                    root.player?.PlayPause();
                } else {
                    root.expanded = !root.expanded;
                }
            }
        }
    }

    // ------------------------------------------------------------------ card (popup)
    fullRepresentation: Item {
        id: card
        Layout.preferredWidth: T.capsule.cardWidth
        Layout.minimumWidth: T.capsule.cardWidth
        Layout.maximumWidth: T.capsule.cardWidth
        Layout.preferredHeight: content.implicitHeight + Kirigami.Units.largeSpacing * 2
        Layout.minimumHeight: Layout.preferredHeight
        Layout.maximumHeight: Layout.preferredHeight

        // Seek position while dragging, in microseconds; -1 when not dragging.
        property real dragValue: -1
        readonly property real shown: dragValue >= 0 ? dragValue : root.position

        // Wash: the cover's colour from the top left, fading out.
        Rectangle {
            anchors.fill: parent
            radius: Math.max(0, T.radius.popup - 6)
            gradient: Gradient {
                orientation: Gradient.Vertical
                GradientStop { position: 0.0; color: Qt.alpha(root.glow, T.capsule.cardWashAlpha) }
                GradientStop { position: 1.0; color: Qt.alpha(root.glow, 0.0) }
            }
        }

        ColumnLayout {
            id: content
            anchors.fill: parent
            anchors.margins: Kirigami.Units.largeSpacing
            spacing: Kirigami.Units.largeSpacing

            RowLayout {
                spacing: Kirigami.Units.largeSpacing
                Layout.fillWidth: true

                Item {
                    Layout.preferredWidth: T.capsule.cardArt
                    Layout.preferredHeight: T.capsule.cardArt
                    Kirigami.ShadowedImage {
                        anchors.fill: parent
                        visible: root.artUrl.length > 0
                        source: root.artUrl
                        sourceSize: Qt.size(T.capsule.cardArt * 2, T.capsule.cardArt * 2)
                        fillMode: Image.PreserveAspectCrop
                        radius: T.radius.control + 4
                        shadow.size: 12
                        shadow.color: Qt.rgba(0, 0, 0, 0.35)
                        shadow.yOffset: 3
                    }
                    Rectangle {
                        anchors.fill: parent
                        visible: !(root.artUrl.length > 0)
                        radius: T.radius.control + 4
                        color: Qt.alpha(Kirigami.Theme.textColor, 0.08)
                        Kirigami.Icon {
                            anchors.centerIn: parent
                            width: parent.width / 2
                            height: width
                            source: root.playerIcon
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        enabled: root.player?.canRaise ?? false
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: { root.player.Raise(); root.expanded = false; }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    PlasmaComponents3.Label {
                        Layout.fillWidth: true
                        text: root.track || root.identity
                        font.weight: Font.DemiBold
                        font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.15
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                    PlasmaComponents3.Label {
                        Layout.fillWidth: true
                        visible: text.length > 0
                        text: [root.artist, root.album].filter(s => s.length > 0).join(" — ")
                        opacity: 0.75
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                    RowLayout {
                        spacing: Kirigami.Units.smallSpacing
                        opacity: 0.55
                        Kirigami.Icon {
                            Layout.preferredWidth: Kirigami.Units.iconSizes.small
                            Layout.preferredHeight: Kirigami.Units.iconSizes.small
                            source: root.playerIcon
                        }
                        PlasmaComponents3.Label {
                            text: root.identity
                            font: Kirigami.Theme.smallFont
                            textFormat: Text.PlainText
                        }
                    }
                }
            }

            // Seek bar: thin track, filled part, round handle that grows on hover.
            ColumnLayout {
                Layout.fillWidth: true
                visible: root.length > 0
                spacing: 2

                Item {
                    id: bar
                    Layout.fillWidth: true
                    Layout.preferredHeight: 16
                    readonly property real fraction: root.length > 0 ? Math.min(1, Math.max(0, card.shown / root.length)) : 0

                    Rectangle {
                        id: trackLine
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: 4
                        radius: 2
                        color: Qt.alpha(Kirigami.Theme.textColor, 0.18)
                        Rectangle {
                            width: Math.max(height, parent.width * bar.fraction)
                            height: parent.height
                            radius: 2
                            color: Kirigami.Theme.textColor
                            opacity: 0.9
                        }
                    }
                    Rectangle {
                        visible: root.canSeek
                        property int size: seekArea.containsMouse || seekArea.pressed ? 14 : 10
                        width: size
                        height: size
                        radius: size / 2
                        x: Math.round(bar.fraction * (bar.width - size))
                        anchors.verticalCenter: parent.verticalCenter
                        color: Kirigami.Theme.backgroundColor
                        border.width: 2
                        border.color: Kirigami.Theme.textColor
                        Behavior on size { NumberAnimation { duration: Kirigami.Units.shortDuration } }
                    }
                    MouseArea {
                        id: seekArea
                        anchors.fill: parent
                        enabled: root.canSeek
                        hoverEnabled: true
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        function valueAt(x) { return Math.min(1, Math.max(0, x / width)) * root.length; }
                        onPressed: mouse => card.dragValue = valueAt(mouse.x)
                        onPositionChanged: mouse => { if (pressed) card.dragValue = valueAt(mouse.x); }
                        onReleased: {
                            if (card.dragValue >= 0 && root.player) {
                                root.player.position = card.dragValue;
                            }
                            card.dragValue = -1;
                        }
                        onCanceled: card.dragValue = -1
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    PlasmaComponents3.Label {
                        text: root.formatTime(card.shown)
                        font: Kirigami.Theme.smallFont
                        opacity: 0.7
                    }
                    Item { Layout.fillWidth: true }
                    PlasmaComponents3.Label {
                        text: "-" + root.formatTime(Math.max(0, root.length - card.shown))
                        font: Kirigami.Theme.smallFont
                        opacity: 0.7
                    }
                }
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: Kirigami.Units.largeSpacing * 2

                PlasmaComponents3.ToolButton {
                    icon.name: Application.layoutDirection === Qt.RightToLeft ? "media-skip-forward" : "media-skip-backward"
                    icon.width: Kirigami.Units.iconSizes.smallMedium
                    icon.height: Kirigami.Units.iconSizes.smallMedium
                    enabled: root.player?.canGoPrevious ?? false
                    onClicked: root.player.Previous()
                    Accessible.name: i18n("Previous track")
                    display: PlasmaComponents3.AbstractButton.IconOnly
                }
                PlasmaComponents3.ToolButton {
                    id: playButton
                    implicitWidth: Kirigami.Units.iconSizes.large
                    implicitHeight: Kirigami.Units.iconSizes.large
                    icon.name: root.playing ? "media-playback-pause" : "media-playback-start"
                    icon.width: Kirigami.Units.iconSizes.medium
                    icon.height: Kirigami.Units.iconSizes.medium
                    enabled: root.playing ? (root.player?.canPause ?? false) : (root.player?.canPlay ?? false)
                    onClicked: root.player.PlayPause()
                    Accessible.name: root.playing ? i18n("Pause") : i18n("Play")
                    display: PlasmaComponents3.AbstractButton.IconOnly
                    background: Rectangle {
                        radius: height / 2
                        color: Qt.alpha(Kirigami.Theme.textColor, playButton.pressed ? 0.22 : playButton.hovered ? 0.16 : 0.10)
                        border.width: playButton.visualFocus ? 2 : 0
                        border.color: Kirigami.Theme.focusColor
                    }
                }
                PlasmaComponents3.ToolButton {
                    icon.name: Application.layoutDirection === Qt.RightToLeft ? "media-skip-backward" : "media-skip-forward"
                    icon.width: Kirigami.Units.iconSizes.smallMedium
                    icon.height: Kirigami.Units.iconSizes.smallMedium
                    enabled: root.player?.canGoNext ?? false
                    onClicked: root.player.Next()
                    Accessible.name: i18n("Next track")
                    display: PlasmaComponents3.AbstractButton.IconOnly
                }
            }
        }
    }
}
