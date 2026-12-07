// A small rounded text button for section headers ("All apps ›", "‹ Back").
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3
import "CoveTokens.js" as T

PC3.AbstractButton {
    id: pill

    property string leadingIcon
    property string trailingIcon

    implicitHeight: 28
    implicitWidth: content.implicitWidth + 22
    hoverEnabled: true
    activeFocusOnTab: true
    Accessible.name: text

    background: Rectangle {
        radius: height / 2
        color: Qt.alpha(Kirigami.Theme.textColor,
                        pill.pressed ? T.launcher.pressAlpha + 0.04
                                     : pill.hovered ? T.launcher.hoverAlpha + 0.04 : T.launcher.fieldAlpha)
        border.width: pill.visualFocus ? 1.5 : 1
        border.color: pill.visualFocus ? Kirigami.Theme.highlightColor
                                       : Qt.alpha(Kirigami.Theme.textColor, T.launcher.outlineAlpha)
        Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
    }

    contentItem: Item {
        RowLayout {
            id: content
            anchors.centerIn: parent
            spacing: 4
            Kirigami.Icon {
                visible: pill.leadingIcon.length > 0
                source: pill.leadingIcon
                implicitWidth: Kirigami.Units.iconSizes.small
                implicitHeight: implicitWidth
            }
            PC3.Label {
                text: pill.text
                textFormat: Text.PlainText
                font: Kirigami.Theme.smallFont
            }
            Kirigami.Icon {
                visible: pill.trailingIcon.length > 0
                source: pill.trailingIcon
                implicitWidth: Kirigami.Units.iconSizes.small
                implicitHeight: implicitWidth
            }
        }
    }
}
