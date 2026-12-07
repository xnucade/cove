// A round icon button for the footer (files, settings, power), with a tooltip.
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3
import "CoveTokens.js" as T

PC3.AbstractButton {
    id: button

    property string iconName

    implicitWidth: 34
    implicitHeight: 34
    hoverEnabled: true
    activeFocusOnTab: true
    display: PC3.AbstractButton.IconOnly
    Accessible.name: text

    PC3.ToolTip.text: text
    PC3.ToolTip.visible: hovered
    PC3.ToolTip.delay: Kirigami.Units.toolTipDelay

    background: Rectangle {
        radius: height / 2
        color: Qt.alpha(Kirigami.Theme.textColor,
                        button.pressed || button.down ? T.launcher.pressAlpha
                                                      : button.hovered ? T.launcher.hoverAlpha : 0)
        border.width: button.visualFocus ? 1.5 : 0
        border.color: Kirigami.Theme.highlightColor
        Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
    }

    contentItem: Item {
        Kirigami.Icon {
            anchors.centerIn: parent
            implicitWidth: Kirigami.Units.iconSizes.small + 2
            implicitHeight: implicitWidth
            source: button.iconName
        }
    }
}
