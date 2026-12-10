// A row in a list page (a network, a sound output): icon, name, a line of status and, on the right,
// a tick or a small action. The current one is marked with a faint accent tile.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3
import "CoveTokens.js" as T

PC3.AbstractButton {
    id: row

    property string iconName
    property string subtitle
    property bool current: false
    property bool busy: false
    property alias trailing: trailingSlot.data

    implicitHeight: T.status.rowHeight
    hoverEnabled: true
    activeFocusOnTab: true
    Accessible.description: subtitle

    background: Rectangle {
        radius: T.radius.tile
        color: row.current ? Qt.alpha(Kirigami.Theme.highlightColor, row.hovered ? 0.22 : 0.16)
                           : Qt.alpha(Kirigami.Theme.textColor,
                                      row.pressed ? T.status.pressAlpha : row.hovered ? T.status.hoverAlpha : 0)
        border.width: row.visualFocus ? 1.5 : 0
        border.color: Kirigami.Theme.highlightColor
        Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
    }

    contentItem: RowLayout {
        spacing: 10

        Kirigami.Icon {
            Layout.leftMargin: 6
            Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
            Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
            source: row.iconName
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            PC3.Label {
                Layout.fillWidth: true
                text: row.text
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }
            PC3.Label {
                Layout.fillWidth: true
                text: row.subtitle
                visible: text.length > 0
                opacity: 0.65
                font: Kirigami.Theme.smallFont
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }
        }

        PC3.BusyIndicator {
            Layout.preferredWidth: Kirigami.Units.iconSizes.small
            Layout.preferredHeight: Kirigami.Units.iconSizes.small
            visible: row.busy
            running: visible
        }

        Item {
            id: trailingSlot
            Layout.rightMargin: 4
            implicitWidth: childrenRect.width
            implicitHeight: childrenRect.height
        }
    }
}
