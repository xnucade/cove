// A round icon button (back, details, settings), with a tooltip.
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3
import "CoveTokens.js" as T

PC3.AbstractButton {
    id: button

    property string iconName
    property int size: 30

    implicitWidth: size
    implicitHeight: size
    hoverEnabled: true
    activeFocusOnTab: true
    display: PC3.AbstractButton.IconOnly
    Accessible.name: text

    PC3.ToolTip.text: text
    PC3.ToolTip.visible: hovered && text.length > 0
    PC3.ToolTip.delay: Kirigami.Units.toolTipDelay

    background: Rectangle {
        radius: height / 2
        color: Qt.alpha(Kirigami.Theme.textColor,
                        button.pressed || button.down ? T.status.pressAlpha
                                                      : button.hovered ? T.status.hoverAlpha : 0)
        border.width: button.visualFocus ? 1.5 : 0
        border.color: Kirigami.Theme.highlightColor
        Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
    }

    contentItem: Item {
        Kirigami.Icon {
            anchors.centerIn: parent
            implicitWidth: Kirigami.Units.iconSizes.small
            implicitHeight: implicitWidth
            source: button.iconName
        }
    }
}
