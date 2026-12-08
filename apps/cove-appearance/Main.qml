/* Cove Appearance: the whole look of the desktop on one page. Every control applies at once;
   `backend` (C++) writes the user's settings and tells Plasma and KWin to pick them up. */
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Effects
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "CoveTokens.js" as T

Kirigami.ApplicationWindow {
    id: root
    title: qsTr("Appearance")
    width: Kirigami.Units.gridUnit * 42
    height: Kirigami.Units.gridUnit * 48
    minimumWidth: Kirigami.Units.gridUnit * 28
    minimumHeight: Kirigami.Units.gridUnit * 30
    pageStack.globalToolBar.style: Kirigami.ApplicationHeaderStyle.None

    // Motion presets: 0 turns animations off (the reduced-motion setting for the whole desktop).
    readonly property var speeds: [0, 0.5, T.motion.speedFactor, 1.25]
    readonly property var speedNames: [qsTr("Off"), qsTr("Quick"), qsTr("Balanced"), qsTr("Relaxed")]

    Connections {
        target: backend
        function onMessage(text) { root.showPassiveNotification(text) }
    }

    // ---- Opening at a section (`cove-appearance --wallpaper`, e.g. from the desktop's right-click
    // menu). A second start calls showSection() on this window instead of opening another.
    property string pendingSection: typeof startSection === "string" ? startSection : ""

    function showSection(name, instant) {
        const flick = page.flickable;
        if (!flick)
            return;
        const target = name === "wallpaper" ? wallpaperSection : null;
        const y = target ? target.mapToItem(flick.contentItem, 0, 0).y - Kirigami.Units.gridUnit : 0;
        const to = Math.max(0, Math.min(y, flick.contentHeight - flick.height));
        scrollTo.stop();
        if (instant || Kirigami.Units.longDuration === 0) {
            flick.contentY = to;
        } else {
            scrollTo.to = to;
            scrollTo.start();
        }
    }

    NumberAnimation {
        id: scrollTo
        target: page.flickable
        property: "contentY"
        duration: Kirigami.Units.longDuration
        easing.type: Easing.OutCubic
    }

    // The page is laid out by the first frame; jump there before anyone sees the top.
    Connections {
        target: root
        enabled: root.pendingSection !== ""
        function onFrameSwapped() {
            const name = root.pendingSection;
            root.pendingSection = "";
            root.showSection(name, true);
        }
    }

    pageStack.initialPage: Kirigami.ScrollablePage {
        id: page
        title: qsTr("Appearance")
        leftPadding: Kirigami.Units.gridUnit * 2
        rightPadding: Kirigami.Units.gridUnit * 2
        topPadding: Kirigami.Units.gridUnit * 2
        bottomPadding: Kirigami.Units.gridUnit * 2

        ColumnLayout {
            spacing: Kirigami.Units.gridUnit * 1.5

            // ---- Header -------------------------------------------------------------------------
            ColumnLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                Kirigami.Heading {
                    text: qsTr("Appearance")
                    level: 1
                    font.weight: Font.Light
                    font.pointSize: T.font.display.size
                }
                QQC2.Label {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    text: qsTr("Make Cove yours. Every change applies right away.")
                    opacity: 0.7
                }
            }

            // ---- Style ----------------------------------------------------------------------------
            Section {
                heading: qsTr("Style")
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.largeSpacing
                    ModeTile { mode: "light"; label: qsTr("Light"); selected: backend.colorMode === "light"; onClicked: backend.setColorMode("light") }
                    ModeTile { mode: "dark"; label: qsTr("Dark"); selected: backend.colorMode === "dark"; onClicked: backend.setColorMode("dark") }
                    ModeTile { mode: "auto"; label: qsTr("Automatic"); selected: backend.colorMode === "auto"; onClicked: backend.setColorMode("auto") }
                }
                QQC2.Label {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    visible: backend.colorMode === "auto"
                    text: qsTr("Light during the day and dark at night.")
                    opacity: 0.7
                    font: Kirigami.Theme.smallFont
                }
            }

            // ---- Accent ---------------------------------------------------------------------------
            Section {
                heading: qsTr("Accent colour")
                Flow {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.largeSpacing
                    Repeater {
                        model: T.accents
                        Swatch {
                            required property var modelData
                            name: modelData.name
                            colors: [modelData.color]
                            selected: !backend.accentFromWallpaper && backend.accent.toLowerCase() === modelData.color.toLowerCase()
                            onClicked: backend.setAccent(modelData.color)
                        }
                    }
                    Swatch {
                        name: qsTr("Match wallpaper")
                        colors: ["#E2574C", "#E2AA48", "#4CC38A", "#4F9BFF", "#B79CFF"]
                        selected: backend.accentFromWallpaper
                        onClicked: backend.setAccentFromWallpaper(true)
                    }
                }
            }

            // ---- Wallpaper ------------------------------------------------------------------------
            Section {
                id: wallpaperSection
                heading: qsTr("Wallpaper")
                Flow {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.largeSpacing
                    Repeater {
                        model: backend.wallpapers
                        WallpaperTile {
                            required property var modelData
                            name: modelData.name
                            author: modelData.author
                            preview: modelData.preview
                            selected: backend.wallpaper === modelData.path
                            onClicked: backend.setWallpaper(modelData.path)
                        }
                    }
                }
            }

            // ---- Dock -----------------------------------------------------------------------------
            Section {
                heading: qsTr("Dock")
                QQC2.Label {
                    Layout.fillWidth: true
                    visible: !backend.dockFound
                    wrapMode: Text.WordWrap
                    text: qsTr("Cove's dock isn't installed, so these settings are unavailable.")
                    opacity: 0.7
                }
                SettingRow {
                    label: qsTr("Size")
                    enabled: backend.dockFound
                    QQC2.Label { text: qsTr("Small"); opacity: 0.6; font: Kirigami.Theme.smallFont }
                    QQC2.Slider {
                        id: dockSize
                        Layout.preferredWidth: Kirigami.Units.gridUnit * 12
                        from: 40; to: 96; stepSize: 2
                        // 0 means Cove's default size.
                        value: backend.dockSize > 0 ? backend.dockSize : Math.round(Kirigami.Units.gridUnit * T.space.dockHeight / 18)
                        onMoved: dockTimer.restart()
                        Accessible.name: qsTr("Dock size")
                        Timer { id: dockTimer; interval: 250; onTriggered: backend.setDockSize(dockSize.value) }
                    }
                    QQC2.Label { text: qsTr("Large"); opacity: 0.6; font: Kirigami.Theme.smallFont }
                }
                SettingRow {
                    label: qsTr("Position")
                    enabled: backend.dockFound
                    Segmented {
                        options: [qsTr("Left"), qsTr("Bottom"), qsTr("Right")]
                        values: ["left", "bottom", "right"]
                        current: backend.dockPosition
                        onPicked: (value) => backend.setDockPosition(value)
                    }
                }
                SettingRow {
                    label: qsTr("Hide automatically")
                    hint: qsTr("Show the dock only when the pointer reaches the screen edge.")
                    enabled: backend.dockFound
                    QQC2.Switch {
                        checked: backend.dockAutoHide
                        onToggled: backend.setDockAutoHide(checked)
                        Accessible.name: qsTr("Hide the dock automatically")
                    }
                }
                SettingRow {
                    label: qsTr("Magnify icons")
                    hint: qsTr("Icons grow as the pointer passes over them.")
                    enabled: backend.dockFound
                    QQC2.Switch {
                        checked: backend.dockMagnify
                        onToggled: backend.setDockMagnify(checked)
                        Accessible.name: qsTr("Magnify dock icons")
                    }
                }
            }

            // ---- Windows --------------------------------------------------------------------------
            Section {
                heading: qsTr("Windows")
                SettingRow {
                    label: qsTr("Corner roundness")
                    QQC2.Label { text: qsTr("Subtle"); opacity: 0.6; font: Kirigami.Theme.smallFont }
                    QQC2.Slider {
                        id: corners
                        Layout.preferredWidth: Kirigami.Units.gridUnit * 12
                        from: T.radius.window; to: 28; stepSize: 1
                        value: backend.cornerRadius
                        onMoved: cornerTimer.restart()
                        Accessible.name: qsTr("Window corner roundness")
                        Timer { id: cornerTimer; interval: 150; onTriggered: backend.setCornerRadius(corners.value) }
                    }
                    QQC2.Label { text: qsTr("Round"); opacity: 0.6; font: Kirigami.Theme.smallFont }
                }
                SettingRow {
                    label: qsTr("Window buttons")
                    Segmented {
                        options: [qsTr("Left"), qsTr("Right")]
                        values: ["left", "right"]
                        current: backend.buttonsOnLeft ? "left" : "right"
                        onPicked: (value) => backend.setButtonsOnLeft(value === "left")
                    }
                }
            }

            // ---- Glass ----------------------------------------------------------------------------
            Section {
                heading: qsTr("Glass")
                QQC2.Label {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    text: qsTr("The top bar, dock, menus, search and notifications are frosted glass. Windows and documents always stay solid, so text stays easy to read.")
                    opacity: 0.7
                    font: Kirigami.Theme.smallFont
                }
                SettingRow {
                    label: qsTr("Frost")
                    QQC2.Label { text: qsTr("Clear"); opacity: 0.6; font: Kirigami.Theme.smallFont }
                    QQC2.Slider {
                        id: frost
                        Layout.preferredWidth: Kirigami.Units.gridUnit * 12
                        from: 1; to: 15; stepSize: 1
                        value: backend.glassStrength
                        onMoved: frostTimer.restart()
                        Accessible.name: qsTr("Glass frost")
                        Timer { id: frostTimer; interval: 150; onTriggered: backend.setGlassStrength(frost.value) }
                    }
                    QQC2.Label { text: qsTr("Frosted"); opacity: 0.6; font: Kirigami.Theme.smallFont }
                }
                SettingRow {
                    label: qsTr("Liquid edges")
                    hint: qsTr("Light bends softly at the edges of glass, like a lens.")
                    QQC2.Switch {
                        checked: backend.liquidEdges
                        onToggled: backend.setLiquidEdges(checked, T.glass.refraction)
                        Accessible.name: qsTr("Liquid edges")
                    }
                }
            }

            // ---- Motion ---------------------------------------------------------------------------
            Section {
                heading: qsTr("Motion")
                SettingRow {
                    label: qsTr("Animation speed")
                    hint: motion.value === 0 ? qsTr("Animations are off everywhere. Windows and menus appear instantly.") : ""
                    QQC2.Slider {
                        id: motion
                        Layout.preferredWidth: Kirigami.Units.gridUnit * 12
                        from: 0; to: root.speeds.length - 1; stepSize: 1; snapMode: QQC2.Slider.SnapAlways
                        value: {
                            let best = 0;
                            for (let i = 0; i < root.speeds.length; ++i)
                                if (Math.abs(root.speeds[i] - backend.animationSpeed) < Math.abs(root.speeds[best] - backend.animationSpeed)) best = i;
                            return best;
                        }
                        onMoved: backend.setAnimationSpeed(root.speeds[Math.round(value)])
                        Accessible.name: qsTr("Animation speed")
                        Accessible.description: root.speedNames[Math.round(value)]
                    }
                    QQC2.Label {
                        Layout.minimumWidth: Kirigami.Units.gridUnit * 4
                        text: root.speedNames[Math.round(motion.value)]
                    }
                }
            }

            // ---- Reset ----------------------------------------------------------------------------
            QQC2.Button {
                Layout.alignment: Qt.AlignRight
                text: qsTr("Restore Cove Defaults")
                icon.name: "edit-reset"
                onClicked: {
                    backend.setAccent(T.light.accent);
                    backend.setColorMode("auto");
                    backend.setWallpaper("/usr/share/wallpapers/" + T.defaultWallpaper);
                    if (backend.dockFound) {
                        backend.setDockPosition("bottom");
                        backend.setDockAutoHide(false);
                        backend.setDockMagnify(true);
                        backend.setDockSize(0);
                    }
                    backend.setCornerRadius(T.radius.window);
                    backend.setButtonsOnLeft(false);
                    backend.setGlassStrength(T.glass.blurStrength);
                    backend.setLiquidEdges(true, T.glass.refraction);
                    backend.setAnimationSpeed(T.motion.speedFactor);
                    backend.reload();
                }
            }
        }
    }

    // ================================================================================ components
    // Inline components cannot see this file's ids, so everything they need comes in as properties.

    // A titled card.
    component Section: ColumnLayout {
        id: section
        property string heading
        default property alias content: body.data
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing * 2

        Kirigami.Heading {
            text: section.heading
            level: 3
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: body.implicitHeight + Kirigami.Units.gridUnit * 1.5
            radius: T.radius.card
            Kirigami.Theme.colorSet: Kirigami.Theme.View
            Kirigami.Theme.inherit: false
            color: Kirigami.Theme.backgroundColor
            border.width: 1
            border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.1)

            ColumnLayout {
                id: body
                anchors.fill: parent
                anchors.margins: Kirigami.Units.gridUnit * 0.75
                spacing: Kirigami.Units.largeSpacing
            }
        }
    }

    // Label (and optional hint) on the left, controls on the right.
    component SettingRow: RowLayout {
        id: row
        property string label
        property string hint
        default property alias controls: holder.data
        Layout.fillWidth: true
        spacing: Kirigami.Units.largeSpacing

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            QQC2.Label { text: row.label; Layout.fillWidth: true; elide: Text.ElideRight }
            QQC2.Label {
                Layout.fillWidth: true
                visible: row.hint.length > 0
                text: row.hint
                wrapMode: Text.WordWrap
                opacity: 0.6
                font: Kirigami.Theme.smallFont
            }
        }
        RowLayout {
            id: holder
            spacing: Kirigami.Units.smallSpacing
        }
    }

    // A row of mutually exclusive buttons.
    component Segmented: RowLayout {
        id: seg
        property var options: []
        property var values: []
        property string current
        signal picked(string value)
        spacing: 0
        Repeater {
            model: seg.options
            QQC2.Button {
                required property int index
                required property string modelData
                text: modelData
                checkable: true
                checked: seg.values[index] === seg.current
                onClicked: seg.picked(seg.values[index])
            }
        }
    }

    // A miniature desktop drawn from the palette: wallpaper wash, a window, the dock.
    component MiniDesktop: Rectangle {
        id: mini
        property var pal: T.light
        property bool dark: false
        gradient: Gradient {
            GradientStop { position: 0; color: mini.dark ? mini.pal.background : Qt.lighter(mini.pal.accent, 1.9) }
            GradientStop { position: 1; color: mini.dark ? Qt.darker(mini.pal.accent, 1.6) : mini.pal.accentHover }
        }
        Rectangle {  // top bar
            width: parent.width; height: parent.height * 0.07
            color: mini.pal.chrome; opacity: 0.85
        }
        Rectangle {  // window
            x: parent.width * 0.18; y: parent.height * 0.18
            width: parent.width * 0.6; height: parent.height * 0.5
            radius: 4
            color: mini.pal.surface
            border.color: mini.pal.border
            Row {
                x: 5; y: 4; spacing: 3
                Repeater {
                    model: 3
                    Rectangle {
                        required property int index
                        width: 5; height: 5; radius: 2.5
                        color: index === 0 ? mini.pal.windowClose : mini.pal.textDisabled
                    }
                }
            }
            Column {
                x: 8; y: 16; spacing: 4
                Rectangle { width: mini.width * 0.32; height: 3; radius: 1.5; color: mini.pal.text; opacity: 0.7 }
                Rectangle { width: mini.width * 0.42; height: 3; radius: 1.5; color: mini.pal.textSecondary; opacity: 0.5 }
                Rectangle { width: mini.width * 0.24; height: 3; radius: 1.5; color: mini.pal.accent }
            }
        }
        Rectangle {  // dock
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom; anchors.bottomMargin: parent.height * 0.05
            width: parent.width * 0.42; height: parent.height * 0.12
            radius: height / 3
            color: mini.pal.chrome; opacity: 0.85
        }
    }

    // Light / Dark / Automatic choice.
    component ModeTile: QQC2.AbstractButton {
        id: tile
        property string mode
        property string label
        property bool selected
        Layout.fillWidth: true
        implicitHeight: previewBox.height + caption.implicitHeight + Kirigami.Units.smallSpacing * 3
        Accessible.role: Accessible.RadioButton
        Accessible.name: label
        Accessible.checked: selected

        contentItem: Item {
            Rectangle {  // selection ring
                id: ring
                anchors.fill: previewBox
                anchors.margins: -4
                radius: T.radius.control + 6
                color: "transparent"
                border.width: tile.visualFocus ? 3 : 2
                border.color: Kirigami.Theme.highlightColor
                opacity: tile.selected || tile.visualFocus ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
            }
            Item {
                id: previewBox
                width: parent.width - 8
                x: 4; y: 4
                height: width * 10 / 16
                clip: true
                scale: tile.pressed ? 0.98 : 1
                Behavior on scale { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                MiniDesktop {
                    width: parent.width; height: parent.height
                    pal: tile.mode === "dark" ? T.dark : T.light
                    dark: tile.mode === "dark"
                    radius: T.radius.control + 2
                }
                Item {  // Automatic: the right half is dark
                    visible: tile.mode === "auto"
                    x: parent.width / 2; width: parent.width / 2; height: parent.height
                    clip: true
                    MiniDesktop {
                        x: -parent.x; width: previewBox.width; height: previewBox.height
                        pal: T.dark; dark: true
                        radius: T.radius.control + 2
                    }
                }
            }
            QQC2.Label {
                id: caption
                anchors.top: previewBox.bottom
                anchors.topMargin: Kirigami.Units.smallSpacing * 2
                anchors.horizontalCenter: parent.horizontalCenter
                text: tile.label
                font.weight: tile.selected ? Font.DemiBold : Font.Normal
            }
        }
    }

    // A round colour swatch; more than one colour makes a rainbow (the "match wallpaper" choice).
    component Swatch: QQC2.AbstractButton {
        id: sw
        property string name
        property var colors: []
        property bool selected
        implicitWidth: Kirigami.Units.gridUnit * 2
        implicitHeight: implicitWidth
        Accessible.role: Accessible.RadioButton
        Accessible.name: name
        Accessible.checked: selected
        QQC2.ToolTip.visible: hovered
        QQC2.ToolTip.text: name
        QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay

        contentItem: Item {
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: "transparent"
                border.width: 2
                border.color: Kirigami.Theme.textColor
                opacity: sw.selected || sw.visualFocus ? 0.85 : 0
                Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
            }
            Rectangle {
                anchors.fill: parent
                anchors.margins: 4
                radius: width / 2
                color: sw.colors.length > 0 ? sw.colors[0] : "gray"
                gradient: sw.colors.length > 1 ? rainbow : null
                scale: sw.pressed ? 0.9 : (sw.hovered ? 1.06 : 1)
                Behavior on scale { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                Gradient {
                    id: rainbow
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: sw.colors.length > 1 ? sw.colors[0] : "gray" }
                    GradientStop { position: 0.25; color: sw.colors.length > 1 ? sw.colors[1] : "gray" }
                    GradientStop { position: 0.5; color: sw.colors.length > 2 ? sw.colors[2] : "gray" }
                    GradientStop { position: 0.75; color: sw.colors.length > 3 ? sw.colors[3] : "gray" }
                    GradientStop { position: 1.0; color: sw.colors.length > 4 ? sw.colors[4] : "gray" }
                }
                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: Kirigami.Units.iconSizes.small; height: width
                    source: "checkmark"
                    isMask: true
                    color: "white"
                    visible: sw.selected
                }
            }
        }
    }

    // A wallpaper thumbnail with rounded corners.
    component WallpaperTile: QQC2.AbstractButton {
        id: wt
        property string name
        property string author
        property string preview
        property bool selected
        implicitWidth: Kirigami.Units.gridUnit * 9
        implicitHeight: implicitWidth * 10 / 16 + label.implicitHeight + Kirigami.Units.smallSpacing * 2
        Accessible.role: Accessible.RadioButton
        Accessible.name: author.length > 0 ? qsTr("%1, by %2").arg(name).arg(author) : name
        Accessible.checked: selected
        QQC2.ToolTip.visible: hovered && author.length > 0
        QQC2.ToolTip.text: qsTr("Photo: %1").arg(author)
        QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay

        contentItem: Item {
            Item {
                id: frame
                width: parent.width
                height: width * 10 / 16
                scale: wt.pressed ? 0.97 : (wt.hovered ? 1.02 : 1)
                Behavior on scale { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }

                Image {
                    id: img
                    anchors.fill: parent
                    source: wt.preview
                    sourceSize.width: 400
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    visible: false
                    layer.enabled: true
                }
                Rectangle {
                    id: mask
                    anchors.fill: parent
                    radius: T.radius.control + 2
                    visible: false
                    layer.enabled: true
                }
                MultiEffect {
                    anchors.fill: parent
                    source: img
                    maskEnabled: true
                    maskSource: mask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1.0
                }
                Rectangle {  // selection ring
                    anchors.fill: parent
                    anchors.margins: -4
                    radius: T.radius.control + 6
                    color: "transparent"
                    border.width: wt.visualFocus ? 3 : 2
                    border.color: Kirigami.Theme.highlightColor
                    opacity: wt.selected || wt.visualFocus ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
                }
            }
            QQC2.Label {
                id: label
                anchors.top: frame.bottom
                anchors.topMargin: Kirigami.Units.smallSpacing * 2
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: wt.name
                font: Kirigami.Theme.smallFont
            }
        }
    }
}
