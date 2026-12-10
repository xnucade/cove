// Label (and optional hint) on the left, controls on the right.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

RowLayout {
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
