/* Appearance: the whole look of the desktop on one page. Every control applies at once;
   `appearance` (C++) writes the user's settings and tells Plasma and KWin to pick them up. */
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Effects
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "CoveTokens.js" as T

SettingsPage {
    id: page
    title: qsTr("Appearance")
    subtitle: qsTr("Make Cove yours. Every change applies right away.")
    iconName: "palette-symbolic"
    tint: "Purple"

    // Motion presets: 0 turns animations off (the reduced-motion setting for the whole desktop).
    readonly property var speeds: [0, 0.5, T.motion.speedFactor, 1.25]
    readonly property var speedNames: [qsTr("Off"), qsTr("Quick"), qsTr("Balanced"), qsTr("Relaxed")]

    sections: ({ wallpaper: wallpaperSection })

    // ---- Style ----------------------------------------------------------------------------
    Section {
        heading: qsTr("Style")
        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing
            ModeTile { mode: "light"; label: qsTr("Light"); selected: appearance.colorMode === "light"; onClicked: appearance.setColorMode("light") }
            ModeTile { mode: "dark"; label: qsTr("Dark"); selected: appearance.colorMode === "dark"; onClicked: appearance.setColorMode("dark") }
            ModeTile { mode: "auto"; label: qsTr("Automatic"); selected: appearance.colorMode === "auto"; onClicked: appearance.setColorMode("auto") }
        }
        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            visible: appearance.colorMode === "auto"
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
                    selected: !appearance.accentFromWallpaper && appearance.accent.toLowerCase() === modelData.color.toLowerCase()
                    onClicked: appearance.setAccent(modelData.color)
                }
            }
            Swatch {
                name: qsTr("Match wallpaper")
                colors: ["#E2574C", "#E2AA48", "#4CC38A", "#4F9BFF", "#B79CFF"]
                selected: appearance.accentFromWallpaper
                onClicked: appearance.setAccentFromWallpaper(true)
            }
        }
    }

    // ---- Wallpaper ------------------------------------------------------------------------
    Section {
        id: wallpaperSection
        heading: qsTr("Wallpaper")
        Flow {
            id: wallFlow
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing
            // As many columns of at least 8 grid units as fit, sharing the full width.
            readonly property int columns: Math.max(2, Math.floor((width + spacing) / (Kirigami.Units.gridUnit * 8 + spacing)))
            readonly property real tileWidth: Math.floor((width - (columns - 1) * spacing) / columns)
            Repeater {
                model: appearance.wallpapers
                WallpaperTile {
                    required property var modelData
                    width: wallFlow.tileWidth
                    name: modelData.name
                    author: modelData.author
                    preview: modelData.preview
                    selected: appearance.wallpaper === modelData.path
                    onClicked: appearance.setWallpaper(modelData.path)
                }
            }
        }
    }

    // ---- Dock -----------------------------------------------------------------------------
    Section {
        heading: qsTr("Dock")
        QQC2.Label {
            Layout.fillWidth: true
            visible: !appearance.dockFound
            wrapMode: Text.WordWrap
            text: qsTr("Cove's dock isn't installed, so these settings are unavailable.")
            opacity: 0.7
        }
        SettingRow {
            label: qsTr("Size")
            enabled: appearance.dockFound
            QQC2.Label { text: qsTr("Small"); opacity: 0.6; font: Kirigami.Theme.smallFont }
            QQC2.Slider {
                id: dockSize
                Layout.preferredWidth: Kirigami.Units.gridUnit * 12
                from: 40; to: 96; stepSize: 2
                // 0 means Cove's default size.
                value: appearance.dockSize > 0 ? appearance.dockSize : Math.round(Kirigami.Units.gridUnit * T.space.dockHeight / 18)
                onMoved: dockTimer.restart()
                Accessible.name: qsTr("Dock size")
                Timer { id: dockTimer; interval: 250; onTriggered: appearance.setDockSize(dockSize.value) }
            }
            QQC2.Label { text: qsTr("Large"); opacity: 0.6; font: Kirigami.Theme.smallFont }
        }
        SettingRow {
            label: qsTr("Position")
            enabled: appearance.dockFound
            Segmented {
                options: [qsTr("Left"), qsTr("Bottom"), qsTr("Right")]
                values: ["left", "bottom", "right"]
                current: appearance.dockPosition
                onPicked: (value) => appearance.setDockPosition(value)
            }
        }
        SettingRow {
            label: qsTr("Hide automatically")
            hint: qsTr("Show the dock only when the pointer reaches the screen edge.")
            enabled: appearance.dockFound
            QQC2.Switch {
                checked: appearance.dockAutoHide
                onToggled: appearance.setDockAutoHide(checked)
                Accessible.name: qsTr("Hide the dock automatically")
            }
        }
        SettingRow {
            label: qsTr("Magnify icons")
            hint: qsTr("Icons grow as the pointer passes over them.")
            enabled: appearance.dockFound
            QQC2.Switch {
                checked: appearance.dockMagnify
                onToggled: appearance.setDockMagnify(checked)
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
                value: appearance.cornerRadius
                onMoved: cornerTimer.restart()
                Accessible.name: qsTr("Window corner roundness")
                Timer { id: cornerTimer; interval: 150; onTriggered: appearance.setCornerRadius(corners.value) }
            }
            QQC2.Label { text: qsTr("Round"); opacity: 0.6; font: Kirigami.Theme.smallFont }
        }
        SettingRow {
            label: qsTr("Window buttons")
            Segmented {
                options: [qsTr("Left"), qsTr("Right")]
                values: ["left", "right"]
                current: appearance.buttonsOnLeft ? "left" : "right"
                onPicked: (value) => appearance.setButtonsOnLeft(value === "left")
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
                value: appearance.glassStrength
                onMoved: frostTimer.restart()
                Accessible.name: qsTr("Glass frost")
                Timer { id: frostTimer; interval: 150; onTriggered: appearance.setGlassStrength(frost.value) }
            }
            QQC2.Label { text: qsTr("Frosted"); opacity: 0.6; font: Kirigami.Theme.smallFont }
        }
        SettingRow {
            label: qsTr("Liquid edges")
            hint: qsTr("Light bends softly at the edges of glass, like a lens.")
            QQC2.Switch {
                checked: appearance.liquidEdges
                onToggled: appearance.setLiquidEdges(checked, T.glass.refraction)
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
                from: 0; to: page.speeds.length - 1; stepSize: 1; snapMode: QQC2.Slider.SnapAlways
                value: {
                    let best = 0;
                    for (let i = 0; i < page.speeds.length; ++i)
                        if (Math.abs(page.speeds[i] - appearance.animationSpeed) < Math.abs(page.speeds[best] - appearance.animationSpeed)) best = i;
                    return best;
                }
                onMoved: appearance.setAnimationSpeed(page.speeds[Math.round(value)])
                Accessible.name: qsTr("Animation speed")
                Accessible.description: page.speedNames[Math.round(value)]
            }
            QQC2.Label {
                Layout.minimumWidth: Kirigami.Units.gridUnit * 4
                text: page.speedNames[Math.round(motion.value)]
            }
        }
    }

    // ---- Reset ----------------------------------------------------------------------------
    QQC2.Button {
        Layout.alignment: Qt.AlignRight
        text: qsTr("Restore Cove Defaults")
        icon.name: "edit-reset"
        onClicked: {
            appearance.setAccent(T.light.accent);
            appearance.setColorMode("auto");
            appearance.setWallpaper("/usr/share/wallpapers/" + T.defaultWallpaper);
            if (appearance.dockFound) {
                appearance.setDockPosition("bottom");
                appearance.setDockAutoHide(false);
                appearance.setDockMagnify(true);
                appearance.setDockSize(0);
            }
            appearance.setCornerRadius(T.radius.window);
            appearance.setButtonsOnLeft(false);
            appearance.setGlassStrength(T.glass.blurStrength);
            appearance.setLiquidEdges(true, T.glass.refraction);
            appearance.setAnimationSpeed(T.motion.speedFactor);
            appearance.reload();
        }
    }

    // ================================================================================ components
    // Inline components cannot see this file's ids, so everything they need comes in as properties.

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
        implicitHeight: width * 10 / 16 + label.implicitHeight + Kirigami.Units.smallSpacing * 2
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
