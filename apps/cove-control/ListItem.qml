// One clickable line in a card: icon, title and subtitle, then anything in `trailing`.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "CoveTokens.js" as T

QQC2.AbstractButton {
    id: item
    property string iconName
    property string subtitle
    property bool current
    property bool busy
    default property alias trailing: tail.data
    Layout.fillWidth: true
    hoverEnabled: true
    implicitHeight: Math.max(Kirigami.Units.gridUnit * 2.4, content.implicitHeight + Kirigami.Units.smallSpacing * 2)
    Accessible.name: subtitle.length > 0 ? text + ", " + subtitle : text

    background: Rectangle {
        anchors.fill: parent
        anchors.leftMargin: -Kirigami.Units.smallSpacing * 2
        anchors.rightMargin: -Kirigami.Units.smallSpacing * 2
        radius: T.radius.control
        color: Kirigami.Theme.textColor
        opacity: item.pressed ? 0.1 : item.hovered || item.visualFocus ? 0.05 : 0
        Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
    }

    contentItem: RowLayout {
        id: content
        spacing: Kirigami.Units.largeSpacing
        Kirigami.Icon {
            visible: item.iconName.length > 0
            implicitWidth: Kirigami.Units.iconSizes.smallMedium
            implicitHeight: implicitWidth
            source: item.iconName
            color: item.current ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            QQC2.Label {
                Layout.fillWidth: true
                text: item.text
                elide: Text.ElideRight
                font.weight: item.current ? Font.DemiBold : Font.Normal
            }
            QQC2.Label {
                Layout.fillWidth: true
                visible: item.subtitle.length > 0
                text: item.subtitle
                elide: Text.ElideRight
                opacity: 0.6
                font: Kirigami.Theme.smallFont
            }
        }
        QQC2.BusyIndicator {
            visible: item.busy
            running: visible
            implicitWidth: Kirigami.Units.iconSizes.smallMedium
            implicitHeight: implicitWidth
        }
        RowLayout {
            id: tail
            spacing: Kirigami.Units.smallSpacing
        }
    }
}
