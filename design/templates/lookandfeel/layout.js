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

var launcher = bar.addWidget("org.kde.plasma.kickoff");
launcher.currentConfigGroup = ["General"];
launcher.writeConfig("icon", "cove-logo-symbolic");
// Seeded once into the activity database (that is what favoritesPortedToKAstats=false asks for);
// entries for apps that are missing are skipped by the launcher.
launcher.writeConfig("favorites", [
    "preferred://browser",
    "org.kde.dolphin.desktop",
    "org.kde.konsole.desktop",
    "org.kde.discover.desktop",
    "org.kde.kate.desktop",
    "org.cove.appearance.desktop",
    "systemsettings.desktop"
]);
launcher.writeConfig("favoritesPortedToKAstats", false);

bar.addWidget("org.kde.plasma.appmenu");
bar.addWidget("org.kde.plasma.panelspacer");
// What's playing, as a capsule next to the status icons (folds away when nothing plays).
bar.addWidget("org.cove.nowplaying");
var tray = bar.addWidget("org.kde.plasma.systemtray");
// The capsule replaces the tray's media icon. The tray enables every item it hasn't seen before,
// so the media item is marked as seen and taken out of the enabled list; the rest stay as Plasma
// set them.
function configList(v) { return !v ? [] : (typeof v === "string" ? v.split(",") : v); }
var media = "org.kde.plasma.mediacontroller";
tray.currentConfigGroup = ["General"];
var known = configList(tray.readConfig("knownItems"));
if (known.indexOf(media) < 0) known.push(media);
tray.writeConfig("knownItems", known);
tray.writeConfig("extraItems", configList(tray.readConfig("extraItems")).filter(function (id) { return id !== media; }));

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

var grid = dock.addWidget("org.kde.plasma.kickoff");
grid.currentConfigGroup = ["General"];
grid.writeConfig("icon", "view-app-grid-symbolic");
grid.writeConfig("favoritesDisplay", 0);       // 0 = grid
grid.writeConfig("applicationsDisplay", 0);    // 0 = grid
grid.writeConfig("favorites", [
    "preferred://browser",
    "org.kde.dolphin.desktop",
    "org.kde.konsole.desktop",
    "org.kde.discover.desktop",
    "org.kde.kate.desktop",
    "org.cove.appearance.desktop",
    "systemsettings.desktop"
]);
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
var tasks = dock.addWidget("org.kde.plasma.icontasks");
tasks.currentConfigGroup = ["General"];
tasks.writeConfig("launchers", launchers.join(","));
tasks.writeConfig("showOnlyCurrentDesktop", false);
tasks.writeConfig("indicateAudioStreams", true);
tasks.writeConfig("iconSpacing", 1);

try { dock.addWidget("org.kde.plasma.marginsseparator"); } catch (e) { print("cove layout: " + e); }
dock.addWidget("org.kde.plasma.trash");
