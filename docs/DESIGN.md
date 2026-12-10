# Cove design

Cove should feel calm, quiet and obvious: light surfaces, one blue accent, soft depth, few
borders, nothing that asks for attention it hasn't earned.

## One source of truth

Every colour, font, radius, spacing value, shadow, timing, wallpaper palette and sound lives in
[`design/tokens.json`](../design/tokens.json). [`design/generate.py`](../design/generate.py)
turns it into everything Cove ships:

| Output | Used by |
|---|---|
| `plasma/color-schemes/CoveLight.colors`, `CoveDark.colors` | Plasma + all Qt/KDE apps |
| `plasma/kdeglobals` | `/etc/xdg/kdeglobals`: fonts, light scheme, auto light/dark |
| `aurorae/CoveLight`, `CoveDark` | window title bars and buttons |
| `plasma/desktoptheme/cove` | Plasma Style: glass panels, popups, tooltips, dock tiles |
| `lookandfeel/org.cove.desktop[.dark]` | Global Themes: desktop layout, splash, defaults |
| `sddm/cove` | login screen |
| `plymouth/cove` | boot splash |
| `grub/cove` | boot menu (shown when Shift/Esc is held) |
| `konsole/` | terminal colours + Cove profile |
| `qml/CoveTokens.js` | every QML surface Cove writes (installer, welcome, About, Appearance, panel widgets) |
| `settings/` | `/etc/xdg` defaults: KWin effects + glass, cursors, application style tuning, lock screen, SDDM |
| `kstyle/covemetrics.h` | menu sizes and alphas for the Cove application style (`cove-style`) |
| `calamares/stylesheet.qss` | installer widgets |
| `wallpapers/<Id>` | five procedural 5120×2880 wallpapers with dark variants |
| `sounds/cove` | quiet procedural sound theme |
| `branding/` | logo (SVG, PNG sizes, symbolic) |

Templates that need tokens (`design/templates/`) use `@dotted.token.path@` placeholders; an
unknown token fails the build. **No other file may hardcode a colour.**

Run `python3 design/generate.py --out build/generated` (≈5 s) to see everything locally.

## Accessibility

- The generator checks 19 foreground/background pairs in both modes against WCAG AA
  (4.5:1 for text, 3:1 for large text and UI parts) and fails the build if one misses.
- Every Cove-written control has a visible keyboard focus ring and an accessible name.
- Animations use the `motion` tokens and follow Plasma's animation speed (0 = reduced motion).

## Light, dark and auto

`kdeglobals` sets `AutomaticLookAndFeel=true` with `org.cove.desktop` (light) and
`org.cove.desktop.dark` (dark), so Plasma follows the time of day. Users pick Light, Dark or
Automatic in Settings → Appearance. Wallpapers switch to their dark
image on their own.

## Desktop

- **Top bar** (`space.topBarHeight`): Cove menu (logo) · app menu · … · Now Playing · status
  icons · clock. Floating: a rounded glass strip `space.panelGap` from the screen edge, so its
  menus open as floating cards. It settles against the edge while a window is maximised and
  stays glass (it is always Plasma's "translucent" panel).
- **Status area**: kept calm. Cove's status menu (`status.*`, `apps/plasmoids/org.cove.status`)
  shows network, sound and battery as one group of 16 px icons sharing one hover tile; the tray
  beside it keeps only the camera and microphone indicators while in use and notifications while
  there are any. Clipboard, disks, keyboard layout, printers and KDE Connect live one click away
  under a thin chevron, in the glass "Status and Notifications" card. A little space separates
  the icons from the clock. An open item is marked by the same soft tile as hover, not an
  underline.
- **Clock** (`clock.*`, `apps/plasmoids/org.cove.clock`): `ddd d MMM` then the time, both at the
  status icons' size (Plasma's clock grows with the bar), in the same colour, 12-hour
  time without a leading zero. Click: a card with today's date, a month grid (weeks start on the
  region's first day, today in the accent, arrows and Today to move) and a link to Date & Time.
- **Status menu** (`status.*`): one card, sized exactly to its content (no fixed popup size).
  Quick-toggle tiles in two columns: Wi-Fi (or Network on machines without Wi-Fi), Bluetooth,
  Do Not Disturb and Dark Mode; a tile is a rounded card with an accent circle when on, and an
  arrow for its details. Below: brightness (one slider per display that supports it) and volume
  as knobless, filled bars whose icon end mutes; power-mode pills when the power profiles
  daemon offers more than one; the battery with time left on laptops; a settings button. Pages
  slide in place of the main view: Wi-Fi networks (with the password asked inline, under the
  network) and sound output. Middle-click on the icons mutes; scrolling changes the volume. Dark
  Mode switches the same way Cove Appearance does (Cove's light/dark global themes, a custom
  accent kept).
- **Now Playing** (`capsule.*`, `apps/plasmoids/org.cove.nowplaying`): while anything plays, a
  pill in the top bar with a hairline outline, the round cover, the title and three small level
  bars, washed from the left with the cover's main colour (clamped so dark or pale covers still
  glow). It folds away when nothing plays. Click opens a card: big cover (click to raise the
  player), title, artist — album, a seek bar with a thumb that grows under the pointer, elapsed
  and remaining time, and previous / play-pause / next, all over a wash of the cover colour.
  Middle-click play-pauses. It replaces the status area's media icon (the tray is told it has
  already seen that item, so it isn't added back).
- **Dock** (`space.dockHeight`, `dock.*`, `apps/cove-dock`): Cove's own dock app, a window of its
  own above the desktop rather than a Plasma panel, so icons can grow past the glass. A denser
  glass slab than the top bar (more tint, a brighter hairline and a deeper shadow,
  `radius.dock`), floating `space.dockGap` above the edge, centred and only as long as its
  icons. App grid first, a hairline divider, the apps, another divider and the trash last
  (`dock.endPadding`, `dock.iconGap`, `dock.dividerSpace`). Icons stand on the glass with no
  tile of their own. Under the pointer the icons magnify (`dock.magnifyScale`, spreading
  `dock.magnifyRange` icons either side on a cosine falloff, easing over `dock.magnifyMs`); the
  icon under the pointer stays put and the glass grows around it. A running app has a small dot
  (`dock.dot`, `dock.dotAlpha`) in the glass between the icon and the screen edge
  (`dock.dotRoom`), red while the app asks for attention. A pressed icon darkens
  (`dock.pressDarken`), as does one whose menu is open or that files are held over. Hovering
  shows the name at once in a small glass label past the magnified icon (`dock.labelGap`); rest
  on a running app for `dock.previewDelay` and the label grows into a card of live window
  previews (`dock.preview*`, up to `dock.previewMax` side by side, `dock.previewMaxSide` on a
  side dock): click one to raise it, its close button or a middle-click to close it. An app hops
  away from the edge (`dock.bounce`, `dock.bounceMs`) until its window appears, once when it's
  added, and `dock.attentionHops` times when it asks for attention. Click a running app to raise
  it (again to minimise, which pours the window into its icon with the Magic Lamp effect; a
  group cycles its windows), middle-click for a new window. Right-click opens a Cove menu: the
  app's windows, then Open and Remove from Dock for a pin, or New Window, Keep in Dock, Hide and
  Quit for a running app. Drag an icon along the dock to move it, off the dock or onto the trash
  to remove it (the label reads "Remove from Dock"). Drag an app in from the launcher or a file
  manager and the icons part where it will land; drop files on an app to open them with it, or
  on the trash to trash them. The trash fills when it has something in it, opens in Files, and
  its menu empties it. The app grid opens the launcher card flush with the dock, standing off
  the glass by `space.dockGap`: on a bottom dock it's as long as the glass (as many
  `launcher.tileWidth` columns as fit, stretched to fill, at least `launcher.compactColumns`),
  on a side dock its top lines up with the glass's. The dock dodges windows by default (hides
  while one overlaps it), or auto-hides, or stays put and keeps windows clear of it; hidden, it
  slides into the edge (`dock.hideDelay`, `dock.hideMs`) and comes back when the pointer or a
  drag reaches the edge (`dock.edgeStrip`). Pins and settings live in `covedockrc` (`Launchers`,
  `Size`, `Position` bottom/left/right, `Hiding` dodge/autohide/never, `Magnify`,
  `MagnifyScale`); with no pins saved it shows Cove's default apps. Live session adds "Install
  Cove" first.
- **Launcher** (`launcher.*`, `apps/plasmoids/org.cove.launcher`): Cove's own app launcher, the
  same card on the dock's app grid and on the top bar's logo. A rounded glass card: a
  search pill on top, then **Pinned** apps as a grid of icon tiles with an "All apps" pill, and
  **Recent** apps and files in two columns. All apps is an A to Z list with letter headings;
  typing anywhere searches apps, settings and files, grouped by kind, with the first result
  selected so Enter opens it. Pages slide and fade into each other. Tiles and rows get a soft
  rounded tile under the pointer (`launcher.hoverAlpha`, `radius.tile`) and a faint accent tile
  with a ring for the keyboard selection. A footer band runs to the card's edges: the user's
  picture and name (opens account settings), then round Files, Settings and Power buttons
  (Power opens Lock, Log Out, Switch User, Sleep, Restart, Shut Down). Right-click any item to
  pin or unpin it, plus its own actions. Pins are shared by both launchers and seeded once with
  browser, Files, Terminal, Discover, Kate, Appearance and Settings. The Meta key opens
  it.
- **Windows**: one surface. The title bar has the window's own colour, so it runs straight into
  toolbars and page headers with no line between them (the title is centred). Minimise,
  maximise and close sit together in one capsule at the **right** (`windowControls.*`): a
  pill with a hairline, a short dash, a filled rounded square and a cross, always visible (not
  colour-only). Under the pointer a soft round spot appears behind a symbol; close's spot is
  coral. Dialogs keep the whole capsule and draw unavailable symbols faint. The Appearance app
  can move the capsule to the left; the order stays the same. Title bar
  `space.titlebarHeight`, corners `radius.window`, a soft shadow (`shadow.windowEffect`) that
  is lighter on inactive windows, and a hairline outline.
- **Controls** (`controls.*`, `radius.control`): in apps, buttons and fields have rounder
  corners, a quiet outline and a faint lift under the pointer (no accent ring; keyboard focus
  keeps one). The default button of a dialog is filled with the accent, with white text,
  lighter under the pointer and darker when pressed. Toolbar buttons show a soft tile under the
  pointer. In Plasma popups (`widgets/button`, `lineedit`, `viewitem`, `tabbar` in the Plasma
  Style) buttons and the search field are soft tinted tiles with a hairline, focus is an accent
  ring, list and grid items get a rounded tile under the pointer (`radius.tile`) and an accent
  tint when selected, and the active tab is a tile rather than an underline.
- **Selection**: lists and sidebars select with the exact accent and white text, also in a
  list that doesn't have focus (a sidebar next to the files). Plasma stores a washed-out
  selection whenever an accent is set, so `cove-accent-selection` rewrites it after every
  colour change (see `cove-theme-sync` below).
- **Files** (Dolphin, `files.*`): the sidebar sits on the window surface with no divider, its
  selection pill kept `files.cardGap` off the window edge. The files sit on a rounded card
  (`radius.card`, the view colour, a hairline) inset `files.cardGap` from the sidebar and the
  window edges; everything in it is clipped to that shape, so column headers (no fill of their
  own, a tint under the pointer) and rows never square its corners. In a split view the inactive
  half's card is translucent. The path bar is a soft pill (`files.pathAlpha`, `radius.control`)
  with a thin accent ring on the active half of a split. Scroll bars float with no line, the
  status bar runs under the card, and the toolbar is icons only (`/etc/xdg/dolphinrc`).
- **Terminal**: Konsole with JetBrains Mono, 12 px padding and a faint glass (`glass.terminalOpacity`),
  the one content surface allowed to blur. New windows follow light / dark mode
  (`cove-terminal-theme`, run with `cove-accent-selection` by `cove-theme-sync`, a user path
  unit watching `kdeglobals`).
- **Search**: Meta+Space opens KRunner as a floating box in the centre (Alt+Space still works).
- **Touchpads**: tap to click and natural scrolling by default.
- **Fonts**: Inter for the UI, JetBrains Mono for code.
- **Icons and cursor**: a Cove icon layer (`Cove` / `Cove-Dark`, `icons.*` tokens) over
  Papirus / Papirus-Dark, following the Global Theme (`design/coveicons.py`). It carries:
  - the dock's apps as rounded tiles: a two-tone gradient per app (`appIcons.*`), a soft sheen
    and lip, a faint wave from the logo along the foot, and a white glyph;
  - the apps Cove installs but doesn't pin (Gwenview, Haruna, Spectacle, Ark, Info Center,
    KWrite) in the same tiles, so the app grid matches the dock;
  - Trash (empty and full) in the same tile;
  - folders in the accent colour, so they follow the accent chosen in Appearance, each with a
    white glyph (Home, Desktop, Documents, Downloads, Music, Pictures, Videos, Templates,
    Public, Recent, Favourites);
  - line chevrons (the arrows the status area, menus and lists draw), which follow the colour
    scheme.

  Every other icon comes from Papirus. Bibata Modern Classic cursor (`theme.*` tokens).

## Wallpapers

- **Generated** (`cove-wallpapers`, default Tide): Tide, Shoal, Lagoon, Dune and Aurora are
  drawn by `generate.py` at 5120×2880 from the `wallpapers` tokens, each with a dark variant.
- **Photos** (`cove-photo-wallpapers`): ten 5K photos from Wikimedia Commons — dunes, lakes,
  auroras, fjords, ice, coast and the Webb "Cosmic Cliffs". Originals are pinned by sha256 and
  downloaded at build time; `prepare.py` crops them to 16:9 around a focus point and resizes
  them. Photographer, licence and source page live in `photos.json`, which feeds each
  wallpaper's metadata (shown in the picker) and `/usr/share/licenses/cove-photo-wallpapers/CREDITS`.
  Only CC BY, CC BY-SA and public-domain photos are allowed.

## Glass, corners and motion

- **Glass** (`glass.*`): Better Blur DX replaces KWin's blur. Panels, the dock, menus and
  popups get a frosted blur with a little noise and extra saturation, plus a soft concave
  "liquid" refraction at the edges. Menus are 80 % opaque (`breezerc`) so the glass shows.
- **Menus** (`menu.*`, `radius.menu`, `radius.menuItem`): drawn by the Cove application style
  (`packages/cove-style`, Breeze with Cove's menus). Every menu, including the top bar's, floats
  `menu.barGap` px clear of what opened it with all corners rounded, a hairline outline
  (`glass.hairline`) and the glass behind it. The highlighted item is a solid accent pill with
  white text and icons; checked items show a tick (or a dot for one-of-many), unchecked items
  show nothing; separators are inset and faint (`menu.separatorAlpha`); shortcuts are quieter
  than labels (`menu.shortcutOpacity`). Menu titles in the top bar get the same rounded pill
  (`widgets/menubaritem` in the Plasma Style; hover at `menu.barHoverAlpha`).
- **Plasma Style "Cove"** (`plasma/desktoptheme/cove`, generated): the shapes behind the glass.
  Panels `radius.panel`, popups `radius.popup`, tooltips `radius.tooltip`, each with a rounded
  blur mask, a hairline, a faint white sheen along the top edge and a soft shadow
  (`shadow.panel`, `shadow.popup`). Tint over the blur is `glass.panelOpacity` /
  `popupOpacity` / `tooltipOpacity`; `baseOpacity` where blur is off; panels go fully opaque
  next to a maximised window. Every colour comes from the active colour scheme, so one style
  serves light and dark. Popup headers and footers reach the rounded corners; dock tiles are
  drawn by the same style. Plasma's "opaque" panel background (`solid/`) is the dock's slab, and
  only the dock draws it. Its label and menus look under `solid/` too, so it carries the same
  glass popup and tooltip as everywhere else.
- **Corners** (`radius.window`): KDE Rounded Corners rounds all four window corners with a
  squircle and a hairline outline from the palette, and draws the window shadow too, so
  outline and shadow follow one curve (the Aurorae decoration draws neither). Maximised and
  full-screen windows are square.
- **Motion** (`motion.*`): animation speed 0.85×; Geometry Change animates maximise, tiling
  and resizes; Magic Lamp for minimise; windows dim behind authentication dialogs. Wobbly
  windows stay off.
- **Fallback**: compiled effects only load into the KWin they were built for. If Better Blur
  DX fails to load after a KWin update, `cove-effects-guard` turns the stock blur on for that
  session so the desktop never loses its glass (logged in the journal).

## Settings app

`cove-control` ("Settings") is Cove's one settings window, in Appearance's style: a sidebar of
coloured icon tiles (grouped Device / Personal / System, with a search field) and pages built
from the same parts — a large light heading with the page's tile, rounded cards
(`radius.card`), label-left / control-right rows, searchable pickers in a small card over the
page (layouts, time zones), and an accent "More … settings ›" link at
the end of each page to KDE's detailed page for rare options (opened on its own with
kcmshell6). Pages:

- **Wi-Fi & Network**: Wi-Fi and airplane-mode switches, networks in range with an inline
  password field (Plasma's network module, as in the status menu), and **Remote Login** (the
  SSH server, off by default; on, it shows `ssh user@address` and opens the firewall).
- **Bluetooth**: on/off and paired devices (connect / disconnect); Add Device… runs Bluedevil's
  wizard.
- **Sound**: output and input volume with mute, and the device lists (Plasma's volume module).
- **Displays**: brightness per display, Night Light on/off and warmth (KWin `[NightColor]`),
  and a row that opens the arrangement window (resolution, scale, layout).
- **Mouse & Trackpad**: pointer speed, natural scrolling, tap to click, ignore while typing,
  primary button; set through KWin's input-device D-Bus, which applies and saves them
  (`kcminputrc`). Rows only show when the hardware supports them.
- **Keyboard**: input sources (add from a searchable list of xkeyboard-config's layouts,
  reorder, remove; `kxkbrc`, which KWin applies at once), key repeat with delay and speed and a
  field to try it, Num Lock at sign-in, and a link to keyboard shortcuts.
- **Power & Battery**: charge and the power mode (power-profiles-daemon).
- **Appearance**: Light / Dark / Automatic, accent colour (nine tokenised accents that all pass
  4.5:1 with white text, or "Match wallpaper"), wallpaper, dock size / position / auto-hide /
  magnification, window corner radius and button side, glass strength and liquid edges, and
  motion speed (Off / Quick / Balanced / Relaxed). Every change applies live through KConfig
  (the dock follows `covedockrc` as it's written), KWin and Plasma shell D-Bus; "Restore Cove
  Defaults" puts the token values back.
- **Notifications**: Do Not Disturb, critical alerts while it's on, sounds.
- **Users**: your name, picture (Plasma's stock pictures or your own, cropped square) and
  password through AccountsService; changing the password asks an administrator to confirm
  through polkit and then offers to change the wallet's password too. Other people are listed;
  adding and managing accounts opens KDE's page.
- **Date & Time**: a large clock, the time zone (a searchable list of places with their
  country and offset), network time or setting the date and time by hand (systemd-timedated,
  confirmed through polkit), and the top bar clock's 24-hour time and date.
- **Updates & Recovery**: the Cove version, updates ready to install (the background
  download's list) with a button into Discover's updates, the background-download switch, and
  the snapshots (newest first, pre/post pairs shown once, described by what ran) with
  **Restore…**: a card says what changes, restores through `cove-rollback-apply` and offers
  **Restart Now**.
- **About**: model, name, processor, memory, graphics, storage, version, kernel.
- **All Settings**: every KDE page System Settings would list (minus kiosk-hidden ones),
  searchable; the sidebar search offers it for anything without a Cove page.

**Keyboard shortcuts** (Meta+/, `cove-control --shortcuts`): the screen dims and a card lists
the shortcuts worth knowing in groups (getting around, windows, desktops, apps, session), each
as key caps. They are read from `kglobalshortcutsrc`, so a changed shortcut shows as changed
and a switched-off one is left out. Esc, a click, losing focus or Meta+/ again closes it.

**Snap layouts** (`cove-snap`, a KWin script in cove-settings): while a window is dragged, a
short pill waits at the top of its screen; bring the pointer up and it opens into a glass bar
of five layouts (halves, two-thirds + one-third, thirds, half + two quarters, quarters), each a
miniature of the screen. Hovering a zone lights it in the accent and shows an accent outline
where the window will land (`radius.window`, gaps of `theme.tilingGap`); letting go there
fills it. Meta+Z opens the same bar for the active window, to click.

**Windows programs** (`cove-control --windows-app`, the default app for .exe and .msi): a small
window says the file is a Windows program and offers, in a card: look for a version for Cove
in Discover (searching for a name guessed from the file: "SpotifySetup.exe" → "Spotify"),
open it with Bottles (or get Bottles from Flathub through Discover), or run it with Wine when
Wine is installed. A note says Steam runs most Windows games.

**Firmware**: fwupd and its UEFI part are installed, so Discover's updates include device
firmware (LVFS); `fwupd-refresh.timer` keeps the list fresh.

One place per setting, one app per job. "Appearance" and "About This Computer" are entries
that open Settings at that page (`cove-control --page appearance|about`). KDE's System
Settings stays installed for its pages but is left out of the app grid and menus
(`/etc/xdg/menus/applications-merged/cove-settings.menu`); typing its name still finds it. The
status menu's and launcher's settings buttons open `cove-settings:<page>` links, which Plasma
launches through KIO so an open Settings window comes forward. Settings runs as one window:
opening it again switches the open one to the page asked for.

The desktop's right-click menu is Cove's own (`org.cove.desktopmenu`, a Plasma
containment-actions plugin in `apps/cove-control/desktopmenu`): the desktop's own items (new
folder, paste, arrange, icon size), then **Change Wallpaper…**, which opens Settings at
Appearance scrolled to its wallpaper section, **Display Settings…** (the Displays page) and
Enter Edit Mode. Plasma's "Desktop and Wallpaper" dialog is out of the menu and its
Ctrl+Shift+D shortcut is cleared; System Settings' Wallpaper page is hidden (a kiosk
restriction in `/etc/xdg/kdeglobals`).

## Boot and login

GRUB menu hidden (1 s, Shift/Esc shows the themed menu with the snapshot list) → Plymouth →
SDDM → Plasma splash (logo + progress) → desktop.

Login (`login.*`, `design/templates/sddm/Main.qml`): at rest, the date and a large light time
over the lightly shaded wallpaper, with "Press a key or click to log in". Any key, click or
scroll wakes it: the wallpaper blurs, the time rises and shrinks, and a glass card comes up
(avatar, name, password pill with show/hide and an accent Log In button that turns into a
spinner). Keys typed at rest land in the password field. Caps Lock and a failed try show just
under the card; other users show as chips below it when there are several. Corners: the mark and
computer name, session and keyboard layout (only when there is a choice), and round Sleep /
Restart / Shut Down buttons named on hover. Left untouched with an empty field for `login.idle`
seconds it rests again.

Lock screen (`design/templates/lockscreen/LockScreen.qml`, same `login.*` sizes): the same rest
and awake states, card and buttons as the login, so locking and logging in look like one thing.
At rest the pointer is hidden; a key, click or mouse move wakes it, and it rests again after
`login.lockIdle` seconds. Under the card: Caps Lock, Slow Keys and system messages on a dark pill
(legible on light wallpapers), then Plasma's media controls in a glass strip. Fingerprint and
smartcard hints show in the card when set up, with a chip per unlock method when there are
several. Corners: battery (top right), on-screen keyboard and layout (bottom left), Sleep,
Hibernate and Switch User (bottom right). With no password to type it shows an Unlock button.

Plymouth: a still of the dark aurora (`aurora.png`, rendered small by the generator and scaled
once at boot) fades up, the logo rises in over a soft glow that breathes on a ~5 s cycle, and a
thin white line under it fills, eased, with boot progress. Shutdown and reboot show the logo only.
Encrypted disks get a frosted pill with a padlock and dots in the line's place.

**The intro.** The live session and the first login open with the same animation
(`apps/cove-hello/Intro.qml`): the aurora wakes, the Cove mark fills and its waves draw on, then
"Welcome" cycles through eight languages (blur + letter-spacing settle) before the title lands.
Any click or key skips it. Shared pieces: `Aurora.qml` (dark or light, five drifting washes),
`CoveMark.qml` (the logo as shapes, with draw-on and glow), `PillButton.qml`.

**First login** (`cove-hello`, autostart once per user; `cove-hello --again` replays it): the
intro → *Get Started* → choose Light, Dark or Auto on miniature desktops → three tips → *Start
Using Cove*. It never runs in the live session.

## Installer

In the live session the welcome window plays the intro, then offers **Try Cove** (glass pill)
or **Install Cove** (solid pill).

Calamares runs its QML ("q") modules with every page drawn by Cove
(`installer/branding/cove/<module>.qml`): Welcome · Location · Keyboard · Disk · Account ·
Review, then Installing and Done. Fullscreen, light, page colour `#F7F8FC`, white cards with
hairlines, pill buttons; shared bits are `CoveUi.js` (palette + sizes from the tokens),
`PageScaffold` (title block, rise-in, scroll only on overflow, `compact` for list pages),
`CoveList` / `CoveSelect` (searchable lists, popover picker), `CoveField`, `CoveButton`,
`CoveIcon` (drawn 24-grid icons).
- Top bar (`calamares-sidebar.qml`, `sidebar: qml,top`): mark + name, the steps with ticks for
  the done ones and a track filling to the current one.
- Bottom bar (`calamares-navigation.qml`): Cancel left, Back + Continue right; hidden on Done.
- Welcome: the mark over a light aurora, language picker, a live "checking this computer" card.
- Location: region chips, a searchable city list, language and formats with readable names.
- Keyboard: layout and variant lists side by side, model picker, a box to try it.
- Account: initials avatar, name / username / computer name, password + confirm (show/hide),
  one status line, automatic-login switch.
- Review: one card per step, staggered in.
- Installing (`show.qml`): breathing mark over the light aurora, one note about Cove at a time
  (8 s), dots; Calamares' own progress line and step text below are styled in the QSS.
- Done: a ring closes and a check draws on, then *Restart Now* / *Keep Exploring*; on failure a
  cross, the message and copyable details.
- The disk page is still Calamares' widget page; the generated `stylesheet.qss` matches it to
  the rest (cards, pills, radio dots, thin progress line).

