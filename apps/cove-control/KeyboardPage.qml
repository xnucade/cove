// Keyboard: input sources, key repeat, Num Lock, and links to shortcuts and KDE's page for the rest.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "CoveTokens.js" as T

SettingsPage {
    id: page
    title: qsTr("Keyboard")
    subtitle: qsTr("Input sources, key repeat and shortcuts.")
    iconName: "input-keyboard-symbolic"
    tint: "Graphite"
    sections: ({ layouts: layoutsSection, shortcuts: shortcutsSection })

    Component.onCompleted: keyboard.load()

    // A small rounded label with the layout's short name: "EN", "DE".
    component Badge: Rectangle {
        property alias text: badgeLabel.text
        implicitWidth: Math.max(implicitHeight * 1.4, badgeLabel.implicitWidth + Kirigami.Units.smallSpacing * 2)
        implicitHeight: Kirigami.Units.iconSizes.smallMedium
        radius: T.radius.control
        color: "transparent"
        border.width: 1
        border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.35)
        QQC2.Label {
            id: badgeLabel
            anchors.centerIn: parent
            font.pixelSize: parent.implicitHeight * 0.5
            font.weight: Font.DemiBold
        }
    }

    Section {
        id: layoutsSection
        heading: qsTr("Input sources")
        description: keyboard.layouts.length > 1 && keyboard.switchShortcut.length > 0
            ? qsTr("The first one is used when you sign in. Switch between them with %1.").arg(keyboard.switchShortcut)
            : qsTr("Add a layout for each language you type in.")
        Repeater {
            model: keyboard.layouts
            ListItem {
                id: layoutRow
                required property var modelData
                required property int index
                text: modelData.name
                subtitle: index === 0 && keyboard.layouts.length > 1 ? qsTr("Used at sign-in") : ""
                hoverEnabled: false
                Badge {
                    text: layoutRow.modelData.short
                    Layout.rightMargin: Kirigami.Units.smallSpacing
                }
                QQC2.ToolButton {
                    visible: layoutRow.index > 0
                    icon.name: "go-up-symbolic"
                    display: QQC2.AbstractButton.IconOnly
                    text: qsTr("Move up")
                    QQC2.ToolTip.text: text
                    QQC2.ToolTip.visible: hovered
                    QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                    onClicked: keyboard.moveLayout(layoutRow.index, layoutRow.index - 1)
                }
                QQC2.ToolButton {
                    visible: keyboard.layouts.length > 1
                    icon.name: "list-remove-symbolic"
                    display: QQC2.AbstractButton.IconOnly
                    text: qsTr("Remove %1").arg(layoutRow.modelData.name)
                    QQC2.ToolTip.text: qsTr("Remove")
                    QQC2.ToolTip.visible: hovered
                    QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                    onClicked: keyboard.removeLayout(layoutRow.index)
                }
            }
        }
        ListItem {
            text: qsTr("Add Input Source…")
            iconName: "list-add-symbolic"
            onClicked: {
                page.layoutPicker.items = keyboard.availableLayouts();
                page.layoutPicker.open();
            }
        }
    }

    Section {
        heading: qsTr("Typing")
        SettingRow {
            label: qsTr("Key repeat")
            hint: qsTr("Holding a key types it again and again.")
            QQC2.Switch {
                checked: keyboard.repeat
                onToggled: keyboard.setRepeat(checked)
                Accessible.name: qsTr("Key repeat")
            }
        }
        SettingRow {
            label: qsTr("Delay until repeat")
            enabled: keyboard.repeat
            QQC2.Label { text: qsTr("Long"); opacity: 0.6; font: Kirigami.Theme.smallFont }
            QQC2.Slider {
                id: delay
                Layout.preferredWidth: Kirigami.Units.gridUnit * 12
                // A shorter delay is "more", so the slider runs backwards.
                from: 1000; to: 150
                value: keyboard.repeatDelay
                onMoved: delayTimer.restart()
                Accessible.name: qsTr("Delay until repeat")
                Timer { id: delayTimer; interval: 200; onTriggered: keyboard.setRepeatDelay(Math.round(delay.value / 10) * 10) }
            }
            QQC2.Label { text: qsTr("Short"); opacity: 0.6; font: Kirigami.Theme.smallFont }
        }
        SettingRow {
            label: qsTr("Repeat speed")
            enabled: keyboard.repeat
            QQC2.Label { text: qsTr("Slow"); opacity: 0.6; font: Kirigami.Theme.smallFont }
            QQC2.Slider {
                id: rate
                Layout.preferredWidth: Kirigami.Units.gridUnit * 12
                from: 5; to: 60
                value: keyboard.repeatRate
                onMoved: rateTimer.restart()
                Accessible.name: qsTr("Repeat speed")
                Timer { id: rateTimer; interval: 200; onTriggered: keyboard.setRepeatRate(Math.round(rate.value)) }
            }
            QQC2.Label { text: qsTr("Fast"); opacity: 0.6; font: Kirigami.Theme.smallFont }
        }
        QQC2.TextField {
            Layout.fillWidth: true
            placeholderText: qsTr("Type here to try it")
        }
        SettingRow {
            label: qsTr("Num Lock at sign-in")
            Segmented {
                options: [qsTr("On"), qsTr("Off"), qsTr("Leave as is")]
                values: ["0", "1", "2"]
                current: String(keyboard.numLock)
                onPicked: value => keyboard.setNumLock(Number(value))
            }
        }
    }

    Section {
        id: shortcutsSection
        heading: qsTr("Shortcuts")
        ListItem {
            text: qsTr("Keyboard shortcuts")
            subtitle: qsTr("Change the keys for apps, windows and the desktop")
            iconName: "preferences-desktop-keyboard-shortcut-symbolic"
            onClicked: system.openPage("kcm_keys")
            Kirigami.Icon {
                implicitWidth: Kirigami.Units.iconSizes.small
                implicitHeight: implicitWidth
                source: "go-next-symbolic"
                opacity: 0.6
            }
        }
    }

    DetailLink {
        text: qsTr("More keyboard settings")
        page: "kcm_keyboard"
    }

    // Kept out of the page's column, so it doesn't take part in the page's layout.
    readonly property Picker layoutPicker: Picker {
        parent: page
        title: qsTr("Add an input source")
        placeholder: qsTr("Search languages and layouts")
        onPicked: key => keyboard.addLayout(key)
    }
}
