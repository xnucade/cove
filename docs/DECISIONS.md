# Decisions

Short records of choices that aren't obvious from the code. Newest first.

## Lock screen over Plasma's own file, re-applied by a pacman hook (M3+)
Plasma 6 takes the lock screen from the desktop shell package (`lockscreen/LockScreen.qml` in
`org.kde.plasma.desktop`), not from the Global Theme, and the greeter picks the shell from the
same `plasmashellrc` key as plasmashell, so a Cove shell package would move the whole desktop
(and its layout file) with it. Instead `cove-themes` ships its lock screen to
`/usr/share/cove/lockscreen/` and `cove-apply-lockscreen` copies it over Plasma's file; a hook
re-applies it after every `plasma-workspace` install or upgrade (an upgrade puts Plasma's file
back first), and a remove hook restores Plasma's copy (kept in `/var/lib/cove/`). Safe by design:
if the file fails to load (say Plasma renames a QML module), the greeter falls back to its
built-in locker, never locking anyone out. The unlocking logic follows Plasma's `LockScreenUi.qml`
(authenticators, PAM prompts and timeout, unlocking without a password, the password shared
across screens), so the file is GPL-2.0-or-later. Check it on each Plasma minor release.

## Our own top bar clock (M3+)
Plasma's digital clock scales its text to the panel's height, so in Cove's bar it read larger
than everything around it, and its popup is a full agenda view. `org.cove.clock` draws the date
and time at the status icons' size and opens a small month card. It keeps the digital clock's
config keys (`use24hFormat`, `showDate`), so Cove Settings writes either widget, and bars set
up before it keep working.

## Updates: a signed [cove] repo on GitHub Releases, Arch in tested snapshots (M3+)
Until now installed systems never updated: Cove's packages only existed inside the ISO. The user
wanted shipping a change to need nothing more than merging it, and chose GitHub Releases over
hosting a repo on their own domain. How it works:
- CI builds every package with its run number as `pkgrel`. `scripts/repo-prepare.sh` compares a
  fingerprint of each package's contents (files and metadata without version or build date)
  with the published `fingerprints.txt`; only changed packages are signed and uploaded, and the
  ISO carries the published files for the rest, so it ships exactly what installed systems
  have. `scripts/repo-publish.sh` uploads to the `repo` release after the smoke test passes:
  packages, then the signed databases, then the fingerprints, and deletes superseded files
  last, so a run that stops halfway leaves a usable repo.
- Signing: a GPG (ed25519) key, since pacman checks GPG signatures (cosign can't be used).
  Private half in the `COVE_REPO_KEY` secret, public half shipped in `cove-updates` and
  populated by the installer. Only builds of `arch` (later `main`) get the key.
- Arch packages: installed systems read `/etc/pacman.d/cove-mirrorlist` (from `cove-updates`)
  instead of following Arch day by day. Bumping `ARCH_SNAPSHOT` republishes `cove-updates`, so
  everyone moves to a snapshot that passed the build and smoke test. Snapshots before and after
  every update (snap-pac) are the safety net.
- Release assets can't contain `:`, so Cove packages must not use an epoch.
- The Arch Linux Archive asks not to be used as a mirror for heavy traffic. Fine at Cove's
  size; if that changes, point `cove-mirrorlist` at a mirror Cove syncs to its snapshot.

## Reliability and modern defaults (M3+)
After comparing with what current distros ship (Fedora Atomic, Bazzite, CachyOS, Pop!_OS 24,
elementary 8), the user picked these:
- **Install test in CI**: `scripts/install-test.sh` installs the ISO onto a disk image in the
  builder container and boots it with QEMU. Calamares can't run unattended, so the script
  follows its module order and configs and runs the same target scripts from the ISO; it
  would have caught the GRUB "premature end of file" bug. Packages publish only after it
  passes.
- **Background downloads, never background installs**: `cove-update-download` syncs a private
  copy of the databases (`/var/lib/cove/updates/db`, sharing pacman's `local`) and downloads
  with `-Suw`, so the system's own databases never move ahead of what is installed (no partial
  upgrades). Installing stays in Discover. On by default for new installs; a switch in Settings.
- **Updates & Recovery in Settings**: snapshots and restore without restarting into the boot
  menu. Reading needs no password (snapper `ALLOW_GROUPS=wheel`, systemctl, the download's
  list); changes go through pkexec to small root helpers behind their own polkit actions
  (`org.cove.rollback`, `org.cove.system`). `--disable-used-space`: snapper's size calculation
  stalled a VM for minutes.
- **SSH shipped but off**: openssh is installed so Remote Login is a switch, not a package
  install; the switch enables `sshd` and adds the firewall's ssh service.
- **I/O schedulers** (`60-cove-ioschedulers.rules`): Kyber for NVMe, mq-deadline for other
  SSDs and SD cards, BFQ for spinning disks; virtual disks are left alone. **GameMode**
  installed so games that ask for it get it. `vm.max_map_count` is already Arch's default.
- **No `-debug` packages** (`OPTIONS+=(!debug)` in the builder): they doubled the repo and
  nobody installed them.
- **Keyboard shortcut overlay** (Meta+/), as GNOME and elementary have.
- Not yet: plasma-login-manager (too new to replace SDDM), Secure Boot.

## Making switching easy: Windows programs, snap layouts, firmware (M3+)
The second group from the same comparison, aimed at people coming from Windows:
- **Windows programs** open a Cove helper rather than nothing (or a raw Wine run). A version
  for Cove is offered first, because it works best; Bottles (Flathub) second, since it keeps
  each program in its own prefix and handles runtimes; Wine only if the user installed it.
  Bottles is not preinstalled: it's large, and Discover installs it in one click. The default
  is set in `/etc/xdg/mimeapps.list`, so a user's own choice wins.
- **Snap layouts** as Cove's own KWin script instead of a decoration change: Aurorae can't
  show a popup on the maximise button, and a bar at the top while dragging works with every
  window. KWin keeps the pointer during a move, so the overlay takes no input and hit-tests
  the cursor; Meta+Z gives the same bar to click. Plain geometry, not KWin's tile tree, so it
  doesn't fight the user's own tiles (Meta+T).
- **Firmware** through fwupd + Discover (LVFS), the same place as every other update.

## Our own app and folder icons over Papirus (M3+)
Papirus, Tela Circle and Colloid were compared on the live machine: under Cove's layer the dock
looked almost the same with each, and only Files changed. The user chose to draw our own rather
than swap the base. `design/coveicons.py` draws the dock's apps (Files, Terminal, Discover,
Kate, Elisa, Appearance, Settings) and the apps Cove installs but doesn't pin (Gwenview,
Haruna, Spectacle, Ark, Info Center, KWrite) as gradient tiles with a faint wave from the logo along the
foot, Trash in the same tile, and the folders in the accent colour through KDE's
`ColorScheme-Accent` stylesheet class (as Breeze does), so they follow the accent picked in
Appearance. Papirus still supplies every other icon. Plain SVG only (no filters, masks or clip
paths), since QtSvg draws them. Firefox keeps its own icon (a trademark). Settings and
Appearance use their own icon names (`org.cove.*`), also in hicolor, so they keep their icons
under any icon theme.

## Cove Settings: our own settings window, with KDE's pages behind it (M3+)
The user found System Settings plain next to Appearance (generic sidebar icons, cramped pages)
and wanted one app per job. Restyling System Settings isn't possible from outside (its pages
are each KCM's own QML), so Cove Settings (`apps/cove-control`, replacing cove-appearance)
grows the Appearance app into a sidebar app with native pages for the everyday settings and
leaves every rare option on KDE's pages, one click away. Notes:
- The pages reuse the Plasma QML modules the status menu already uses (network, volume,
  Bluetooth, notifications, brightness, battery, power profiles), so nothing new is needed
  beyond packages Plasma already pulls in (plasma-nm, plasma-pa, bluez-qt, powerdevil).
- Mouse and trackpad settings go through KWin's input-device D-Bus rather than writing
  `kcminputrc` ourselves: KWin applies them at once and saves them in the same place the KDE
  page does, so the two agree.
- KDE's detailed pages open in their own window (`kcmshell6`), not embedded: KCMs are written
  against System Settings' shell, and embedding them would bring back the look this replaces.
- System Settings is hidden from the app grid with a menu merge file rather than removed or
  given `NoDisplay` (its .desktop file belongs to its package); KRunner search still finds it.
- About This Computer (a bash script and its own QML window in cove-settings) became the About
  page, so there's one place that shows the machine.
- Links from Plasma widgets use a `cove-settings:` URL scheme so they launch through KIO with an
  activation token; a plain command from plasmashell couldn't bring an open window forward.
- Keyboard, Users and Date & Time followed as native pages. Layouts are written to `kxkbrc`
  with change notices (KWin 6.8 watches the file; the older `reloadConfig` D-Bus signal is
  still sent). The layout list leaves out variants named after other companies' products
  (they stay on KDE's page). A new password is hashed with libxcrypt and set through
  AccountsService, as KDE's page does, so polkit asks an administrator (for most people, their
  own password) to confirm. The top bar clock's options go through the shell's scripting API,
  because Plasma holds widget settings in memory and would overwrite a file edit.

## Our own desktop right-click menu, so wallpapers have one home (M3+)
The user liked Appearance but found the desktop's right-click "Desktop and Wallpaper" opening
Plasma's older wallpaper dialog, a second and plainer way to do the same thing. Plasma's standard
menu plugin can switch entries off but can't add a command, and the desktop's file menu has no
hook for empty-space actions, so Cove ships a small containment-actions plugin of its own
(`org.cove.desktopmenu`, built with cove-control (first cove-appearance); libplasma, KIO and KService from the Arch
repos). Notes:
- It's switched on through `[ActionPlugins][0]` in `/etc/skel/.config/plasma-org.kde.plasma.desktop-appletsrc`.
  Plasma reads that group before its shell defaults, and a file holding only that group still
  gets Cove's default layout (no containments → `layout.js` runs). Users created before this
  keep Plasma's menu until they pick "Cove Desktop Menu" under Desktop and Wallpaper → Mouse
  Actions.
- Plasma's appletsrc is opened without cascading, so `/etc/xdg` can't carry this.
- System Settings' Wallpaper page (`kcm_wallpaper`) is hidden with a kiosk restriction rather
  than removed, so undoing it is one line in kdeglobals.
- Appearance is a `KDBusService` unique app; a second start passes its arguments (and the
  activation token) to the open window.

## Installer on Calamares' QML modules; one intro for live and first login (M2/M4)
The user asked for a boot-to-install experience with a proper first-boot animation and a fully
rewritten installer that feels current. Calamares' widget pages can only be restyled so far with
a stylesheet, so the installer now uses its QML modules (`welcomeq`, `localeq`, `keyboardq`,
`usersq`, `summaryq`, `finishedq`) with every page in Cove's branding directory, and QML top and
bottom bars. Notes:
- The q modules read `<module>q.conf`, and their jobs run from the q instances, so the exec
  sequence lists `localeq`, `keyboardq` and `usersq` (not `locale` …).
- The partition page has no QML version; it stays a widget page styled by the QSS.
- Welcome's requirement check only reports progress as translated text, so the page treats the
  check as done once the messages have been quiet for a moment (8 s at most).
- The intro, aurora and mark are plain QML in `apps/cove-hello`; the live welcome and the
  installer pages copy them at package time rather than sharing an import path.
- Plymouth can't run QML, so its aurora is a pre-rendered still from the same washes.

## Dock: a standalone app instead of a widget in a panel (M3+)
The user wanted the dock closer to the familiar desk-top dock: icons that magnify under the
pointer and rise past the glass, a divider before the trash, and a tighter look. A Plasma
panel's thickness is fixed and its widgets are clipped to it, so the earlier widget couldn't do
that (see the next entry). The user chose to rebuild it as `cove-dock` (`apps/cove-dock`, MIT,
our own code): a Qt Quick app whose window is a wlr-layer-shell surface (`layer-shell-qt`, in
the Arch repos), as deep as the biggest icon plus the label and preview card, but only its glass
takes input and blur. It keeps Plasma's `TasksModel`, kpipewire previews, the Cove menu, hops and
drag-and-drop from the widget, and adds magnification, the trash (with Empty Trash) and the
app grid, which opens Cove's launcher card in a full-screen layer of its own. The old
`org.cove.dock` and `org.cove.divider` widgets are gone; the session layout no longer makes a
dock panel. Notes:
- KWin only lets an app list other apps' windows, preview them and see launch feedback if its
  desktop entry asks (`X-KDE-Wayland-Interfaces`), and it finds that entry by the executable's
  path, so `org.cove.dock.desktop`'s `Exec` must be the real path (`/usr/bin/cove-dock`).
- Better Blur DX treats a dock or menu window that doesn't ask for blur as one to blur whole
  (Cove has `BlurDocks` and `BlurMenus` on), and an empty blur region also means "the whole
  window". So both of the dock's windows are layer-shell scope `dock` and always ask for a region:
  the glass, the label and the launcher card, or a single see-through pixel while the dock is
  hidden. Without that the hidden dock left a full-width blurred band at the bottom of the screen,
  and the launcher blurred the whole desktop behind its card.
- KWin turns the layer-shell scope into the window type: `dock` gives a dock, anything else a
  normal window, which the blur effect doesn't treat as a Plasma surface.
- A `HoverHandler` on an item doesn't see the pointer under sibling `MouseArea`s that track
  hover, so magnification follows a handler on the common parent.
- Settings are `covedockrc` keys the dock watches with `KConfigWatcher`, so Cove Appearance
  writes them with `KConfig::Notify` and the dock follows at once; it no longer needs Plasma's
  shell scripting. If another tool rewrites `Launchers`, the dock reorders its rows to match,
  since Plasma's model keeps running apps where they were and would write its own order back.
- The dock runs as the systemd user unit `cove-dock.service`, linked into
  `plasma-workspace.target`, with `Restart=on-failure`, so a crash never leaves the session
  without a dock (an XDG autostart entry starts it once and never again).
- Minimise uses KWin's Magic Lamp (already on), which pours the window into the rectangle the
  dock publishes for each icon (`requestPublishDelegateGeometry`).
- Still missing, as before: unread badges, progress and jump lists (private C++ in the stock
  applet).

## Dock: our own widget instead of Plasma's icon task manager (M3+)
The user asked for Cove's own dock. Two ways were on the table: a standalone layer-shell dock
(full control, but window dodging, struts, multi-screen and the panel's glass all to redo) or our
own task widget inside the existing Plasma dock panel. The user chose the widget, so the panel
keeps floating, centring, dodging windows and the glass slab, and `org.cove.dock` (`cove-widgets`,
MIT, our own code) replaces `org.kde.plasma.icontasks`. One limit of that choice: the panel's
thickness is fixed, so icons can't grow under the pointer. The widget is QML on Plasma's
`org.kde.taskmanager` model (the same `TasksModel` the stock widget uses) and kpipewire's
`org.kde.pipewire` for live previews (`ScreencastingRequest` + `PipeWireSourceItem`). Notes:
- Plasma replaces an app's row as it goes from pin to starting to running, which destroys the
  delegate, so the launch hop lives in the widget's root on one shared clock, keyed by the app's
  launcher URL, and ends at the end of the hop in progress once a window appears.
- `CanLaunchNewInstance` is false for apps with their own new-window action (Firefox), but
  `requestNewInstance` still opens a window, so New Window and middle-click always use it.
- `requestActivate` does nothing on a group parent; the widget cycles the group's windows itself.
- `PlasmaExtras.Menu.addSection` draws blank in the Cove widget style, so the menu has no
  heading; the windows list comes first instead.
- Not possible from QML: unread badges, progress, jump-list actions, recent files and the audio
  indicator live in private C++ inside the stock applet (its `Backend` and Unity launcher API
  are compiled into that plugin), so the dock doesn't have them.
- Second pass, closer to the familiar desk-top dock: no hover tile or pill; a dot on the edge
  side, a press that darkens the icon (a `MultiEffect`, so it works on any icon), a name label
  that turns into the previews card, drag off to remove, and a gap that opens for an app being
  dragged in. The label is our own `PlasmaCore.Dialog` of the tooltip type rather than
  `ToolTipArea`, which has no show delay we can set and can't grow into the card. It's anchored
  to an item stretched from the icon to the dock window's edge plus `dock.labelGap`, so it clears
  the glass rather than sitting on it. Plasma prints "trying to show an empty dialog" the first
  time it shows; the label still appears.
- `PlasmaExtras.Menu.clearMenuItems()` deletes the items itself. Destroying them again threw and
  left the menu unable to open a second time, which is why pins couldn't be removed.
- `Kirigami.Icon` snaps down to standard icon sizes unless `roundToIconSize: false`; with it the
  icons fill their cells.
- The launch hop was 9 px and easy to miss. The panel window reaches past the glass for its
  shadow, so the hop rises 22 px into that margin without being clipped; keep `dock.bounce`
  under `dock.shadowSize`.
- The desktop accepts any drop, so "dropped off the dock" can't be read from the drag's result.
  Instead the dock tracks whether the drag is still over it and removes a pin let go outside.
- Icons are dragged with Qt's own drag (`Drag.Automatic` and a grabbed image), which follows the
  pointer anywhere on Wayland. The launcher's tiles and rows drag their `.desktop` URL as
  `text/uri-list`, so the dock pins them where they're dropped and hops them once.
- Cove Appearance's dock script finds the dock by either widget, so it keeps working on
  installs that still have the old layout.

## Status menu: our own widget instead of the tray's popups (M3+)
After the status-area cleanup the user found the tray's popups too big: lots of blank space
around a few controls. Each tray item's popup sits inside the tray's own expanded view, which
has a 24 × 24 grid-unit minimum compiled into `plasma-workspace`; the tray's QML loads from the
library's resources, so a package override on disk is ignored (an override without a `KPlugin.Id`
even gets the id `metadata` and breaks the applet entry). Rather than patch and rebuild Plasma,
Cove ships `org.cove.status` (`cove-widgets`, MIT, our own code): network, sound and battery
icons, and one card for what they control, its popup size pinned to its content (minimum and
maximum both set to the content size, so Plasma's saved popup size can't stretch it). It reads
and writes through the same modules the stock widgets use: `org.kde.plasma.private.volume`
(plasma-pa), `org.kde.plasma.networkmanagement` (plasma-nm), `org.kde.bluezqt`,
`org.kde.notificationmanager` (Do Not Disturb, shared with the notifications widget), and
powerdevil's brightness and power-profile modules. These are private Plasma APIs and may change
between releases; check the widget after each Plasma update. Notes:
- The layout marks the tray's network, sound, Bluetooth, brightness, battery and displays items
  as seen and leaves them disabled. Volume keys keep working (they live in a KDE daemon, not the
  tray item); the "microphone in use" indicator is started by the status menu instead.
- The Dark Mode tile doesn't use Plasma's own toggle, which would drop a custom accent: it runs
  the same steps as Cove Appearance.

## Status area: fewer icons, Cove chevrons (M3+)
The user found the top bar's right side messy: up to eight status icons in mixed styles (filled
squares and triangles from Papirus next to line icons). The layout script now gives the system
tray a `hiddenItems` list, so only sound, network, battery and the transient indicators stay in
the bar; everything else is in the overflow card. The expander's arrow comes from the icon
theme (`arrow-*-symbolic`), and Papirus' is a filled triangle, so Cove adds a small icon theme of
its own (generated, `cove-themes`) that inherits Papirus and only overrides the arrows with
thin chevrons. Its `index.theme` sets `FollowsColorScheme=true`; without it KDE doesn't recolour
the `ColorScheme-Text` class and the chevron stays dark in dark mode. A Plasma Style `icons/`
override was tried first but Plasma 6's `Kirigami.Icon` ignores those.

## Launcher: our own widget instead of Kickoff (M3+)
The user asked for a cleaner, rounder launcher, closer to a modern Start menu. Kickoff's layout
(sidebar of categories, tab bar in the footer, square header) is fixed in its QML and can't be
reached from a theme, so Cove ships `org.cove.launcher` (package `cove-widgets`, MIT, our own
code) on the same private launcher models Plasma's menus use (`org.kde.plasma.private.kicker`,
from `plasma-workspace`): apps, search runners, recent items, power and session. Notes:
- One widget, two places, the same card in both (a `compact` option with four columns and
  one column of recents exists but isn't used by default). Both use the favourites client
  `org.cove.launcher.favorites`, so pinning in one pins in the other.
- Popups from the dock (an "opaque" panel) look for `solid/dialogs/background`; Cove's Plasma
  Style didn't have one, so they fell back to Breeze's flat card while the top bar's were
  glass. The style now writes the glass popup and tooltip under `solid/` as well.
- The card takes back the popup's own padding so the footer band reaches the rounded edges, as
  Plasma's own popups do with their footers.
- *Risk:* the launcher models are a private Plasma import, like the media model behind Now
  Playing. A Plasma update that renames them makes the widget fail to load; the fix is a
  widget update, and Kickoff stays installed as a fallback.

## Files: card layout drawn by the widget style (M3+)
The user asked for a more modern file manager. Dolphin has no theming of its own beyond the
widget style and its settings, so the Cove style recognises Dolphin's classes by name
(`KItemListContainer`, `PlacesPanel`, `KUrlNavigator`, `DolphinMainWindow`) and draws the card
layout itself, with no Dolphin fork. Details that aren't obvious:
- Dolphin turns the files view's frame off whenever the style gives it a width, so the card is
  painted in place of the frame and the gaps are the view's layout margins, set when the view
  is shown.
- The view's viewport no longer fills; the card takes the colour Dolphin gives the viewport, so
  the dimmed inactive half of a split view still works. The viewport gets a rounded mask
  (aliased, but it only cuts content that sits under the card's anti-aliased edge).
- The path bar is KIO's own line-edit panel (`PE_PanelLineEdit` on `KUrlNavigator`), restyled;
  it applies to the file dialogs' path bars too.
- Places icons stay the icon theme's colour icons: device entries come from Solid and can't be
  swapped for symbolic ones, and a half-monochrome sidebar looked worse.

## Windows as one surface, controls in a capsule, accent selections (M3+)
A closer pass at the LunariaOS look the user pointed at.
- **Title bar = window colour.** The scheme's Header colour and the decoration both use the
  Window colour, and the Cove style no longer draws Breeze's line under the title bar, so title
  bar, toolbar and page header read as one surface. Toolbars still end in a hairline.
- **One capsule for the window buttons.** Aurorae can't draw a shape around a group of buttons,
  so each button is one segment of the pill (left cap, middle, right cap) with no spacing. That
  needs a fixed order, so both sides use `IAX` (minimise, maximise, close) and the Appearance
  app only chooses the side. Aurorae draws disabled buttons in their "deactivated" state rather
  than hiding them, so dialogs keep a whole capsule.
- **Selections are rewritten after Plasma writes them.** With an accent set, Plasma's colour
  applicator stores Selection as the accent at 70 % over the view background with black text
  (plasma-workspace `colorsapplicator.cpp`), which reads as a washed-out tint. There is no
  option for it, so `cove-accent-selection` (run by the `cove-theme-sync` path unit on every
  `kdeglobals` change, idempotent) writes the exact accent and white or black text by contrast,
  then tells running apps to reload. `ChangeSelectionColor=false` stops KColorScheme from
  turning the selection of an unfocused list into a window-coloured tint.
- **Default buttons are the accent.** Breeze marks the default button with a faint accent tint
  and draws an accent ring on hover. The Cove style fills it with the exact accent and keeps the
  ring for keyboard focus only, so the pointer doesn't make every button look selected.

## Top-bar media capsule and dock slab, after LunariaOS (M3+)
The user pointed at LunariaOS's activity bar and dock as the target. Plasma's own media item is
an icon in the status area with a stock popup, and it can't show the title or take the cover's
colour, so Cove ships its own pure-QML widget (`org.cove.nowplaying`, package `cove-widgets`)
on Plasma's private MPRIS model, the same one the stock item uses. The tray's media item is
switched off in the default layout so there is one control, not two. *Risk:* the MPRIS model is
a private Plasma import; a Plasma update can rename it. The widget then fails to load and the
user can re-enable the stock item.

The dock needed to read as one solid object while the top bar stays light glass. Panels have no
per-panel style, but they do have an "opaque" background (`solid/` in a Plasma Style) chosen
per panel, so the dock is set to opaque and `solid/` is drawn as the dock's slab; the top bar is
always "translucent". The side effect: `solid/` would also be what a user gets for any other
panel they set to opaque, which is acceptable. An opaque panel's applets read `solid/` too, so
the task tiles are written there as well.

Task tiles can't place a fixed-size dot (KSvg stretches edges), so the indicator is a pill
whose round ends live in the bottom corners and whose middle stretches; wide side borders keep
it short, and narrower ones make the focused app's pill longer.

## Our own application style for menus: patched Breeze (M3+)
Breeze draws menus as square-topped boxes glued to the top bar, empty checkboxes on unchecked
items, an outlined highlight and full-width separators, and none of that is configurable. The
top bar's menus are plain QMenus inside plasmashell, so only the widget style can change them;
Kvantum was ruled out earlier (app style = tuned Breeze). `cove-style` builds Breeze's style
from the same release with one patch (`packages/cove-style/cove-style.patch`, kstyle only) and
installs it as a separate style, "Cove", so the `breeze` package stays untouched and Plasma
falls back to Breeze if it ever fails to load. Measurements come from the tokens through a
generated header. Notes:
- The Plasma menu bar marks menu edges touching the bar as "seamless" (square). Cove ignores
  that and moves the menu `menu.barGap` px away from the bar instead, so it floats.
- With an accent set, Plasma stores the selection colour as the accent at 70 % over the view
  background with black text. Menus use the exact accent (the focus colour) with white or
  black text by luminance, and hand that palette to the icon loader so monochrome icons match.
  Selections in apps keep Plasma's softer colour.
- It must be rebuilt whenever `breeze` changes version (same rule as the compiled KWin effects).

## Our own Plasma Style instead of Breeze's (M3+)
Breeze's panel and popup frames are nearly opaque with 6 px corners, so the blur barely showed
and popups looked like flat boxes. A generated Plasma Style lets the tokens set tint, radius,
hairline, mask and shadow for panels, popups, tooltips, popup headers and dock tiles. Pieces
are drawn with exact coordinates and filled (not stroked) rings: KSvg sizes frame borders
from each element's bounding box, and both SVG rotations and stroke widths add a fraction of
a pixel that shows up as seams.

## Window shadows from the corners effect, not the decoration (M3+)
With rounded corners the decoration's shadow and outline (drawn for a 12 px Aurorae frame)
didn't match the effect's squircle, which left stray outlines at the corners. The effect now
draws both; the decoration keeps its padding but paints no shadow.

## Konsole follows light / dark by switching the default profile (M3+)
Konsole has no "follow the colour scheme" option. `cove-terminal-theme` (a user path unit on
`kdeglobals`) picks "Cove" or "Cove Dark" by the window background brightness and sets it as
the default for new windows. Open windows keep their colours: switching them would need
Konsole's security-sensitive D-Bus API, which would let any app type into terminals.

## NVK in the live image (M3+)
RTX 20-series and newer NVIDIA cards only get hardware OpenGL from nouveau through NVK
(`vulkan-nouveau`; Mesa runs GL on Vulkan via zink). Without it KWin runs on llvmpipe: no
blur, no animations, and a laggy desktop. Found on real hardware.

## Photo wallpapers downloaded at build time, not committed (M3+)
The ten originals are ~185 MB; keeping them out of git keeps clones small. They're fetched from
upload.wikimedia.org by makepkg and pinned by sha256, so a changed or replaced file fails the
build instead of slipping in. The 5K outputs add ~31 MB to the ISO.

## Visual pass: four AUR add-ons, vendored (M3+)
Better Blur DX, KDE Rounded Corners, Geometry Change and Bibata cursors are vendored from the
AUR into `packages/` (approved). The three KWin effects are compiled against the exact KWin in
the snapshot, so **they must be rebuilt whenever `kwin` changes** — the ISO build does this
automatically because it builds every package from source. On an installed system a KWin
update before Cove's repo exists could leave them unloadable; `cove-effects-guard` falls back
to the stock blur, and corners/geometry simply stop applying (no breakage).

## Better Blur DX over stock blur or Kvantum (M3+)
Stock KWin blur can't blur arbitrary windows or add refraction; Kvantum would replace Breeze
and fight Plasma's own styling. Better Blur DX 2.6 supports Plasma 6.8 (its README is out of
date). Apps keep a tuned Breeze (no scrollbar arrows, centred tabs, minimal drag, translucent
menus).

## Papirus icons (M3+)
Arch-repo package, complete coverage, light and dark variants that switch with the Global
Theme, and a blue default folder colour that already matches Cove's accent.

## Appearance app instead of more System Settings pages (M3+)
A single Kirigami page in our own code (then `apps/cove-appearance`, now a page of Cove
Settings), so the settings people actually change are in one place with previews. It writes the
same keys System Settings does, so the two never disagree.

## Rollback: snapshot boot + "Restore This Snapshot" prompt (M2)
Btrfs layout `@`, `@home`, `@cache`, `@log`, `@snapshots`. snapper (number cleanup, 12 + 6
important) with snap-pac pre/post snapshots around every pacman transaction; grub-btrfs adds
the snapshots to the boot menu, booted read-only through an overlay (`grub-btrfs-overlayfs`).
After booting a snapshot, `cove-rollback-check` explains what happened and offers to make it
permanent; `cove-rollback-apply` (pkexec, `org.cove.rollback`) moves `@` aside to
`@.old-<timestamp>` and snapshots the chosen one to a new `@`. Home is a separate subvolume, so
user files are never rolled back. *Known gap:* old `@.old-*` subvolumes aren't cleaned up
automatically yet.

## The first snapshot is taken last (M2)
"Fresh install" is created after the installer packages are removed and GRUB is configured, then
`grub.cfg` is rebuilt so the snapshot is already in the boot menu on first boot.

## LUKS1 for encrypted installs (M2)
GRUB unlocks the disk itself (no separate `/boot`), and GRUB's LUKS2 support doesn't cover
Argon2. Calamares is set to `luksGeneration: luks1`. Revisit when GRUB handles Argon2 or Cove
moves to systemd-boot + UKIs.

## Installed systems follow the pinned snapshot (M2)
The ISO and the installed system use the Arch Linux Archive snapshot in `cove.conf`, so what was
tested is what gets installed. Since the update channel (below), installed systems follow the
snapshot as Cove moves it.

## Live welcome window before Calamares (M2)
Calamares can't offer "Try" without a cancel-confirmation dialog, so the live session starts with
a small QML window (`cove-welcome`): Try Cove closes it, Install Cove starts the installer. The
dock also carries "Install Cove".

## Calamares from the AUR, vendored (M2)
Calamares and ckbcomp aren't in the Arch repos. Their PKGBUILDs are vendored in `packages/` and
built into the local repo with everything else (approved). Both are removed from installed systems.

## No install-time ETA (M2)
Calamares' slideshow API doesn't expose a time estimate; the progress bar and step text are
shown instead.

## Window decoration: Aurorae SVG theme (M3)
Generated SVGs from tokens instead of a C++ KDecoration plugin: no compiled code to maintain,
survives KWin updates. Limits: bottom corners stay square (Aurorae has no client-area radius),
and wide invisible resize borders need `BorderSize=None`/`NoSides`, which Cove uses.

## NVIDIA: `nvidia-open-dkms`, installed online (M2)
Detected at install time and installed from the network with the matching kernel headers. If
the machine is offline, a marker (`/var/lib/cove/nvidia-pending`) is left for the Setup
Assistant (M4).

## Arch + archiso instead of Fedora Atomic (M1)
See the `fedora-atomic` branch for the earlier prototype.
