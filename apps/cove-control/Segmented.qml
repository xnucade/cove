// A row of mutually exclusive buttons.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts

RowLayout {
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
