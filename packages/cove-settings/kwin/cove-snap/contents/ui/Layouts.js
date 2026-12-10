// Snap layouts: each zone is [x, y, width, height] as fractions of the work area.
.pragma library

var layouts = [
    [[0, 0, 1/2, 1], [1/2, 0, 1/2, 1]],
    [[0, 0, 2/3, 1], [2/3, 0, 1/3, 1]],
    [[0, 0, 1/3, 1], [1/3, 0, 1/3, 1], [2/3, 0, 1/3, 1]],
    [[0, 0, 1/2, 1], [1/2, 0, 1/2, 1/2], [1/2, 1/2, 1/2, 1/2]],
    [[0, 0, 1/2, 1/2], [1/2, 0, 1/2, 1/2], [0, 1/2, 1/2, 1/2], [1/2, 1/2, 1/2, 1/2]]
];

// The window's frame for a zone: `gap` around the edges and between windows, as KWin's own
// tiling does (Cove's tiling gap).
function zoneRect(area, zone, gap) {
    var w = area.width - gap, h = area.height - gap;
    return Qt.rect(Math.round(area.x + gap + zone[0] * w),
                   Math.round(area.y + gap + zone[1] * h),
                   Math.round(zone[2] * w - gap),
                   Math.round(zone[3] * h - gap));
}
