/* Small line icons for the installer, drawn on a 24-unit grid (no icon theme needed). */
import QtQuick
import QtQuick.Shapes

Shape {
    id: icon

    property string kind
    property color color: "#1A1D23"
    property real size: 20
    property real weight: 1.8
    property bool filled: false

    readonly property var paths: ({
        "eye": "M2.5 12 C5 7 8.5 5 12 5 C15.5 5 19 7 21.5 12 C19 17 15.5 19 12 19 C8.5 19 5 17 2.5 12 Z M12 9 A3 3 0 1 1 11.99 9",
        "eye-off": "M2.5 12 C5 7 8.5 5 12 5 C15.5 5 19 7 21.5 12 C19 17 15.5 19 12 19 C8.5 19 5 17 2.5 12 Z M4 4 L20 20",
        "check": "M5 12.5 L10 17.5 L19 7",
        "search": "M10.5 4 A6.5 6.5 0 1 1 10.49 4 M15.5 15.5 L20 20",
        "pin": "M12 21 C12 21 5 14.5 5 9.5 A7 7 0 0 1 19 9.5 C19 14.5 12 21 12 21 Z M12 7 A2.5 2.5 0 1 1 11.99 7",
        "globe": "M12 3 A9 9 0 1 1 11.99 3 M3 12 L21 12 M12 3 C9 6 8 9 8 12 C8 15 9 18 12 21 M12 3 C15 6 16 9 16 12 C16 15 15 18 12 21",
        "keyboard": "M3 6 L21 6 L21 18 L3 18 Z M6.5 9.5 L7.5 9.5 M10 9.5 L11 9.5 M13.5 9.5 L14.5 9.5 M17 9.5 L18 9.5 M6.5 12.5 L7.5 12.5 M17 12.5 L18 12.5 M10 12.5 L14 12.5 M8 15 L16 15",
        "warning": "M12 3.5 L21.5 20 L2.5 20 Z M12 9.5 L12 14 M12 17 L12 17.2",
        "error": "M12 3 A9 9 0 1 1 11.99 3 M12 7.5 L12 13 M12 16.5 L12 16.7",
        "info": "M12 3 A9 9 0 1 1 11.99 3 M12 11 L12 16.5 M12 7.5 L12 7.7",
        "chevron-down": "M6 9.5 L12 15.5 L18 9.5",
        "chevron-right": "M9.5 6 L15.5 12 L9.5 18",
        "disk": "M4 5 L20 5 L20 19 L4 19 Z M4 14 L20 14 M16.5 16.5 L16.5 16.6",
        "user": "M12 4 A4 4 0 1 1 11.99 4 M4.5 20.5 C5.5 16.5 8.5 14.5 12 14.5 C15.5 14.5 18.5 16.5 19.5 20.5",
        "computer": "M3 4.5 L21 4.5 L21 16 L3 16 Z M9 20 L15 20 M12 16 L12 20",
        "clock": "M12 3 A9 9 0 1 1 11.99 3 M12 7 L12 12 L15.5 14",
        "restart": "M19.5 12 A7.5 7.5 0 1 1 16.5 6 M16.5 2.5 L16.5 6.5 L12.5 6.5",
        "lock": "M6 11 L18 11 L18 20 L6 20 Z M8.5 11 L8.5 8 A3.5 3.5 0 0 1 15.5 8 L15.5 11"
    })

    width: size
    height: size
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        scale: Qt.size(icon.size / 24, icon.size / 24)
        strokeColor: icon.color
        strokeWidth: icon.weight * 24 / icon.size
        fillColor: icon.filled ? icon.color : "transparent"
        capStyle: ShapePath.RoundCap
        joinStyle: ShapePath.RoundJoin
        PathSvg { path: icon.paths[icon.kind] || "" }
    }
}
