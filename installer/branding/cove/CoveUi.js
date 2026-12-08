// Cove installer look: one light palette and a few sizes, shared by every page and panel.
// Colours come from CoveTokens.js (generated from design/tokens.json).
.pragma library
.import "CoveTokens.js" as T

var p = T.light;
var font = T.font.ui.family;

var bg = "#F7F8FC";            // window, top bar, bottom bar and page background
var card = "#FFFFFF";
var line = "#E2E6EE";          // hairlines and card borders
var lineStrong = "#CBD1DC";
var ink = p.text;
var inkSoft = p.textSecondary;
var inkFaint = p.textDisabled;
var accent = p.accent;
var accentHover = p.accentHover;
var accentSoft = "#EAF0FD";    // selected rows, focus halos
var onAccent = p.onAccent;
var positive = p.positive;
var positiveSoft = "#E7F5EE";
var negative = p.negative;
var negativeSoft = "#FCEBEA";
var warning = p.neutral;
var warningSoft = "#FBF1DF";

var radiusCard = 20;
var radiusControl = 12;
var controlHeight = 46;

var titleSize = 34;
var bodySize = 16;
var labelSize = 14;
var smallSize = 13;

var fast = T.motion.fast;
var normal = T.motion.normal;
var slow = T.motion.slow;
