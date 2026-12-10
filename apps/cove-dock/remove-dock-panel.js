// Cove's dock used to be a Plasma panel holding the org.cove.dock widget. It's now an app of its
// own (cove-dock), so take the old panel away once, or there would be two docks. Plasma runs this
// once per user.
var ps = panels();
for (var i = 0; i < ps.length; ++i) {
    var ws = ps[i].widgets();
    for (var j = 0; j < ws.length; ++j) {
        if (ws[j].type == "org.cove.dock") {
            ps[i].remove();
            break;
        }
    }
}
