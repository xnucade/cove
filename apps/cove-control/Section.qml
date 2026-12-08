// A titled card. Rows inside are laid out top to bottom.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "CoveTokens.js" as T

ColumnLayout {
    id: section
    property string heading
    property string description
    default property alias content: body.data
    Layout.fillWidth: true
    spacing: Kirigami.Units.smallSpacing * 2

    Kirigami.Heading {
        visible: section.heading.length > 0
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
    Text {
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.smallSpacing
        visible: section.description.length > 0
        text: section.description
        wrapMode: Text.WordWrap
        color: Kirigami.Theme.textColor
        opacity: 0.6
        font: Kirigami.Theme.smallFont
    }
}
