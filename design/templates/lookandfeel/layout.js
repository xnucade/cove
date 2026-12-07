// Cove default desktop: a slim floating top bar and a floating dock. Plasma runs this once, for a new
// user, from the active Look and Feel package. Generated sizes come from design/tokens.json.
// Properties added in later Plasma releases are set inside try{} so an older shell still loads.

function trySet(obj, key, value) {
    try { obj[key] = value; } catch (e) { print("cove layout: cannot set " + key + ": " + e); }
}

// ---- Wallpaper (the package switches to its dark image by itself in dark mode)
var all = desktops();
for (var i = 0; i < all.length; i++) {
    var d = all[i];
    d.wallpaperPlugin = "org.kde.image";
    d.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    d.writeConfig("Image", "file:///usr/share/wallpapers/%%WALLPAPER%%/");
    d.currentConfigGroup = ["General"];
    d.writeConfig("showToolbox", false);
}

// ---- Top bar: logo menu, app menu, then status items and the clock on the right
var bar = new Panel;
bar.location = "top";
bar.height = Math.round(gridUnit * @space.topBarHeight@ / 18);
// Floating, so the bar is a rounded glass strip and its menus open as floating cards. It settles
// against the screen edge while a window is maximised and stays glass. (Plasma's opaque panel
// background is the dock's slab; see the dock below.)
trySet(bar, "floating", true);
trySet(bar, "opacity", "translucent");

// Cove's own launcher (cove-widgets), the same card as the dock's app grid. Pins are shared with the
// dock's copy; the list below seeds them once (entries for missing apps are skipped).
var pins = [
    "preferred://browser",
    "org.kde.dolphin.desktop",
    "org.kde.konsole.desktop",
    "org.kde.discover.desktop",
    "org.kde.kate.desktop",
    "org.cove.appearance.desktop",
    "systemsettings.desktop"
];
var launcher = bar.addWidget("org.cove.launcher");
launcher.currentConfigGroup = ["General"];
launcher.writeConfig("icon", "cove-logo-symbolic");
launcher.writeConfig("compact", false);
launcher.writeConfig("favorites", pins);
launcher.writeConfig("favoritesPortedToKAstats", false);

bar.addWidget("org.kde.plasma.appmenu");
bar.addWidget("org.kde.plasma.panelspacer");
// What's playing, as a capsule next to the status icons (folds away when nothing plays).
bar.addWidget("org.cove.nowplaying");
var tray = bar.addWidget("org.kde.plasma.systemtray");
// Cove's status menu (cove-widgets) takes over network, sound, Bluetooth, brightness, battery and
// displays, and the now-playing capsule takes over media, so the tray keeps app icons,
// notifications and devices. The tray enables every item it hasn't seen before, so those items are
// marked as seen and taken out of the enabled list; the rest stay as Plasma set them.
function configList(v) { return !v ? [] : (typeof v === "string" ? v.split(",") : v); }
var replaced = [
    "org.kde.plasma.mediacontroller",
    "org.kde.plasma.volume",
    "org.kde.plasma.networkmanagement",
    "org.kde.plasma.bluetooth",
    "org.kde.plasma.brightness",
    "org.kde.plasma.battery",
    "org.kde.kscreen"
];
tray.currentConfigGroup = ["General"];
var known = configList(tray.readConfig("knownItems"));
for (var r = 0; r < replaced.length; r++) {
    if (known.indexOf(replaced[r]) < 0) known.push(replaced[r]);
}
tray.writeConfig("knownItems", known);
tray.writeConfig("extraItems", configList(tray.readConfig("extraItems")).filter(function (id) { return replaced.indexOf(id) < 0; }));
// A calm corner: only the camera / mic indicators and notifications (while there are any) sit in
// the bar. The rest stays one click away under the chevron.
tray.writeConfig("hiddenItems", [
    "org.kde.plasma.clipboard",
    "org.kde.plasma.devicenotifier",
    "org.kde.plasma.keyboardlayout",
    "org.kde.plasma.printmanager",
    "org.kde.plasma.manage-inputmethod",
    "org.kde.plasma.dwellclicker",
    "org.kde.plasma.keyboardindicator",
    "org.kde.kdeconnect"
]);
// Network, sound and battery icons, and one card for everything they control.
bar.addWidget("org.cove.status");

// A little air between the status icons and the clock, so the date reads as its own label.
try { bar.addWidget("org.kde.plasma.marginsseparator"); } catch (e) { print("cove layout: " + e); }
var clock = bar.addWidget("org.kde.plasma.digitalclock");
clock.currentConfigGroup = ["Appearance"];
clock.writeConfig("showDate", true);
clock.writeConfig("dateDisplayFormat", "BesideTime");
clock.writeConfig("dateFormat", "custom");
clock.writeConfig("customDateFormat", "ddd d MMM");
clock.writeConfig("use24hFormat", 1);  // 1 = follow the region setting

// ---- Dock: centred, floating, only as long as its icons. App grid and a divider first, trash last.
// "opaque" picks the Plasma Style's solid/ background, which Cove draws as the dock's denser
// glass slab (the top bar never uses it).
var dock = new Panel;
dock.location = "bottom";
dock.height = Math.round(gridUnit * @space.dockHeight@ / 18);
dock.alignment = "center";
dock.hiding = "dodgewindows";
trySet(dock, "floating", true);
trySet(dock, "lengthMode", "fit");
trySet(dock, "opacity", "opaque");

var grid = dock.addWidget("org.cove.launcher");
grid.currentConfigGroup = ["General"];
grid.writeConfig("icon", "view-app-grid-symbolic");
grid.writeConfig("compact", false);
grid.writeConfig("favorites", pins);
grid.writeConfig("favoritesPortedToKAstats", false);
dock.addWidget("org.cove.divider");

var apps = [
    "cove-installer.desktop",          // live session only
    "org.kde.dolphin.desktop",
    "firefox.desktop",
    "org.kde.discover.desktop",
    "org.kde.konsole.desktop",
    "org.kde.elisa.desktop",
    "org.cove.appearance.desktop",
    "systemsettings.desktop"
];
var launchers = [];
for (var j = 0; j < apps.length; j++) {
    if (applicationExists(apps[j])) {
        launchers.push("applications:" + apps[j]);
    }
}
// Cove's own dock widget (cove-widgets): pills, hover tiles, launch hops, window previews and a
// Cove menu, on Plasma's task model.
var tasks = dock.addWidget("org.cove.dock");
tasks.currentConfigGroup = ["General"];
tasks.writeConfig("launchers", launchers);
tasks.writeConfig("showOnlyCurrentDesktop", false);

try { dock.addWidget("org.kde.plasma.marginsseparator"); } catch (e) { print("cove layout: " + e); }
dock.addWidget("org.kde.plasma.trash");
