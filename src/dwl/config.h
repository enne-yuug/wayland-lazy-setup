/*
 * wayland-lazy-setup: dwl set up like the Mac (~/.config on the MacBook):
 *   keys + layout  dwmac/dwmac.toml (Cmd -> Super)
 *   bar            sketchybar/ (Monokai, workspaces left, status right,
 *                  translucent with blur)
 *   borders        borders/bordersrc (JankyBorders: 5px round, focused green)
 *   windows        rounded corners and shadows like macOS; blur behind
 *                  translucent ones (foot, like Ghostty's background-blur);
 *                  the focused one lifted above the rest by its shadow
 * Needs the patches in patches/ (applied by install.sh in order).
 */

/* Taken from https://github.com/djpohly/dwl/issues/466 */
#define COLOR(hex)    { ((hex >> 24) & 0xFF) / 255.0f, \
                        ((hex >> 16) & 0xFF) / 255.0f, \
                        ((hex >> 8) & 0xFF) / 255.0f, \
                        (hex & 0xFF) / 255.0f }
/* appearance */
static const int sloppyfocus               = 1;  /* focus follows mouse */
static const int bypass_surface_visibility = 0;  /* 1 means idle inhibitors will disable idle tracking even if it's surface isn't visible  */
static const unsigned int borderpx         = 2;  /* thinner than JankyBorders' width=5.0 */
static const int gappx                     = 15; /* dwmac [gaps]: 15 everywhere */
static const unsigned int snap             = 32; /* snap pixel */
static const float rootcolor[]             = COLOR(0x1f201bff); /* under the wallpaper */
static float bordercolor[]                 = COLOR(0x27282260); /* JankyBorders inactive BG1 0x60272822 */
static float focuscolor[]                  = COLOR(0x28C840e6); /* JankyBorders active MACOS_GREEN at 90%, like the active workspace */
static const float urgentcolor[]           = COLOR(0xF92672ff); /* Monokai red: the border of a window asking for attention, and its workspace on the bar (patches/15-urgent.diff) */
static const float fullscreen_bg[]         = {0.0f, 0.0f, 0.0f, 1.0f}; /* You can also use glsl colors */

/* bar, like sketchybar/sketchybarrc */
static const int showbar                   = 1;  /* 0 means no bar */
static const int topbar                    = 1;  /* sketchybar position=top */
static const int barheight                 = 36; /* sketchybar has 32; 4 more for the taller pills */
static const int bar_corner_radius         = 0;  /* square, like sketchybar's full-width bar */
/* Intone Mono (Intel One Mono) everywhere, not the Mac's GoMono: no slab
 * serifs, so it suits the round pill and well. size=10pt = 13px at 96 dpi */
static const char *fonts[]                 = { "IntoneMono Nerd Font:size=10", "monospace:size=10" };
/* Instead of fonts on a screen of fewer than coarse_ppi pixels per inch (a big
 * desk monitor, not a laptop): larger, and smoothed in greys, as the colour
 * fringes of subpixel smoothing show there. 0: never */
static const char *coarse_fonts[]         = { "IntoneMono Nerd Font:size=12", "monospace:size=12" };
static const int coarse_ppi                = 110;
/* Monokai, from sketchybar/colors.sh; RRGGBBAA */
static uint32_t colors[][3]                = {
	/*               fg          bg          border (unused) */
	[SchemeNorm] = { 0xF8F8F2ff, 0x272822d9, 0 }, /* WHITE on BAR_COLOR at 85% (sketchybar 0xe6, 90%) */
	[SchemeSel]  = { 0xF8F8F2ff, 0x28C8409e, 0 }, /* active workspace: a MACOS_GREEN pill at 62%, a little of the bar's dark glass showing through so it reads as part of the bar, pressed in (bar_pill, bar_inset below); WHITE on it */
};
/* The bar's background and bordercolor follow the wallpaper; text stays
 * Monokai and the two greens MACOS_GREEN, as on the Mac: ~/.local/bin/wallpaper writes this file, relative to
 * $XDG_CACHE_HOME or ~/.cache, and dwl rereads it whenever it changes
 * (patches/09-theme.diff). Lines "key #rrggbb[aa]", keys bar-bg, bar-fg,
 * sel-bg, sel-fg, border-focus, border-normal; missing ones keep these. */
static const char *themefile               = "wayland-lazy-setup/dwl-colors";

/* rounded corners, shadows and blur, see scenefx */
static const int corner_radius             = 10; /* macOS window corners; 0 disables them */
static const int corner_radius_only_floating = 0; /* 1 means only floating windows have rounded corners */
/* Depth (patches/12-depth.diff): light from above, so shadows fall a little
 * below their window, and the focused window sits higher than the rest:
 * a wider, darker shadow, further down. sigma is the shadow's blur and
 * size, 0 disables it; offset how far down it falls, in pixels */
static const int shadow_sigma              = 24; /* focused window, and the launcher */
static const int shadow_offset             = 10;
static const float shadow_color[]          = COLOR(0x000000b3);
static const int shadow_sigma_unfocused    = 12;
static const int shadow_offset_unfocused   = 5;
static const float shadow_color_unfocused[] = COLOR(0x00000073);
/* the bar's shadow on the gap below it (keep sigma + offset within gappx) */
static const int bar_shadow_sigma          = 10;
static const int bar_shadow_offset         = 3;
static const float bar_shadow_color[]      = COLOR(0x00000080);
/* the bar's bevel, opacities 0..1: white top edge, white sheen fading out
 * by the middle, black shade from the middle down, black bottom edge.
 * All 0 makes the bar flat */
static const float bar_bevel[]             = { 0.10f, 0.04f, 0.07f, 0.20f };
/* the active workspace (and one asking for attention): a pill, as on the
 * Mac's sketchybar (patches/18-pill.diff), bar_pill_height high and
 * centred on the bar, the number plus bar_pill_padx on each side wide */
static const int bar_pill_height           = 26;
static const int bar_pill_padx             = 6;
/* the pill pressed into the bar (patches/16-inset.diff, 18-pill.diff): the
 * shadow its upper edge casts down into it, bar_inset_depth pixels deep,
 * and its round ends cast inwards, bar_inset_side wide, both following the
 * curve; and over its bottom bar_inset_fade pixels it fades back into the
 * bar's colour, so it sinks into the bar rather than sitting on it.
 * Opacities 0..1 of the top and side shadows and of the bar's colour at
 * the very bottom (1: the bar's own). All 0 makes it flat */
static const int bar_inset_depth           = 6;
static const int bar_inset_side            = 2;
static const int bar_inset_fade            = 3;
static const float bar_inset[]             = { 0.45f, 0.15f, 0.50f };
/* the status: one long dark well at the right end (patches/31-well.diff), like
 * an iPod's display, as high as the pill; the workspaces that aren't active
 * lie in one each too (patches/32-recess.diff). Its
 * colour, RRGGBBAA (much darker and the shadow in it no longer shows, so it
 * looks like it floats), and the space inside each end; its icons (Adwaita's
 * symbolic ones, like the house: src/dwl/icons, put there by install.sh)
 * and their size in pixels */
static const uint32_t bar_well             = 0x00000014;
static const int bar_well_padx             = 11;
/* a well pressed in: shadows as bar_inset's, but no fade at the bottom;
 * instead the bar's edge just below it, bar_well_lip high, catches the light.
 * Opacities 0..1 of the top and side shadows and of the white on that edge */
static const int bar_well_lip              = 1;
static const float bar_well_inset[]        = { 0.60f, 0.25f, 0.18f };
static const char bar_icons[]              = "/usr/local/share/wayland-lazy-setup/icons";
static const int bar_icon_size             = 14;
/* blur behind translucent windows and the bar (Ghostty background-blur = 10,
 * sketchybar blur_radius = 20). Tiled windows and the bar reuse one cached
 * blur of the wallpaper; floating ones blur live. 0 passes disables it.
 * brightness and contrast stay 1: scenefx's brightness subtracts (0.9
 * takes 0.1 off every channel, contrast 0.9 adds back 0.05), which turns
 * a dark strip of wallpaper near black behind the bar while the brighter
 * one behind the terminal barely changes, so the two never matched */
static const struct blur_data blur_data    = { .num_passes = 2, .radius = 4, .noise = 0.02f,
                                               .brightness = 1.0f, .contrast = 1.0f, .saturation = 1.1f };

/* While the launcher (rofi) is open, the whole screen behind it, bar
 * included, is blurred with blur_data and dimmed by this (Spotlight-like);
 * patches/10-backdrop.diff. 0 leaves the screen as it is */
static const int launcher_backdrop         = 1;
static const float backdrop_dim[]          = COLOR(0x00000040);

/* tagging: dwmac persistent-workspaces 1..10. 9 is the house, as 9 was
 * always the Mac's own screen there: docked (another monitor is on too) it's
 * the built-in screen's only workspace, and that screen has no bar; the
 * others and the status are on the monitor. On the laptop alone it's an
 * ordinary workspace (28-home.diff) */
static const char *tags[] = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "10" };
static const int home_tag = 8; /* counted from 0 */
/* built-in screens, by the start of the output's name */
static const char *home_monitors[] = { "eDP", "LVDS", "DSI" };
/* the house: Adwaita's go-home-symbolic (src/dwl/home.png, put there by
 * install.sh), in the bar's text colour, and its size in pixels */
static const char home_icon[] = "/usr/local/share/wayland-lazy-setup/home.png";
static const int home_icon_size = 14;

/* logging */
static int log_level = WLR_ERROR;

static const Rule rules[] = {
	/* app_id             title                 tags mask     isfloating   monitor */
	{ "firefox",          "Picture-in-Picture", 0,            1,           -1 },
	/* default/example rule: can be changed but cannot be eliminated; at least one rule must exist */
};

/* layout(s): dwmac master-stack, master on the left */
static const Layout layouts[] = {
	/* symbol     arrange function */
	{ "[]=",      tile },
};

/* monitors */
/* (x=-1, y=-1) is reserved as an "autoconfigure" monitor position indicator
 * WARNING: negative values other than (-1, -1) cause problems with Xwayland clients due to
 * https://gitlab.freedesktop.org/xorg/xserver/-/issues/899 */
static const MonitorRule monrules[] = {
	/* name       mfact  nmaster scale layout       rotate/reflect                x    y */
	/* dwmac default-mfact = 0.7 */
	{ NULL,       0.70f, 1,      1,    &layouts[0], WL_OUTPUT_TRANSFORM_NORMAL,   -1,  -1 },
	/* default monitor rule: can be changed but cannot be eliminated; at least one monitor rule must exist */
};

/* keyboard: left empty, so xkbcommon takes the layout from XKB_DEFAULT_*,
 * which ~/.local/bin/dwl-session sets from the machine's own setting
 * (`localectl set-x11-keymap`, kept in /etc/vconsole.conf), "gb" if none.
 * On the laptop's own keyboard left Alt and left Super swap places, so
 * Super (MODKEY) is next to the space bar where Cmd is on the Mac: udev does
 * that (system/etc/udev/hwdb.d), so other keyboards keep their layout */
static const struct xkb_rule_names xkb_rules = {
	/* can specify fields: rules, model, layout, variant, options */
	.layout = NULL,
	.options = NULL,
};

static const int repeat_rate = 25;
static const int repeat_delay = 600;

/* Trackpad: tap-to-click on, natural scrolling as macOS does by default */
static const int tap_to_click = 1;
static const int tap_and_drag = 1;
static const int drag_lock = 1;
static const int natural_scrolling = 1; /* touchpads only; mice keep the classic direction */
static const int disable_while_typing = 1;
static const int left_handed = 0;
static const int middle_button_emulation = 0;
/* You can choose between:
LIBINPUT_CONFIG_SCROLL_NO_SCROLL
LIBINPUT_CONFIG_SCROLL_2FG
LIBINPUT_CONFIG_SCROLL_EDGE
LIBINPUT_CONFIG_SCROLL_ON_BUTTON_DOWN
*/
static const enum libinput_config_scroll_method scroll_method = LIBINPUT_CONFIG_SCROLL_2FG;

/* You can choose between:
LIBINPUT_CONFIG_CLICK_METHOD_NONE
LIBINPUT_CONFIG_CLICK_METHOD_BUTTON_AREAS
LIBINPUT_CONFIG_CLICK_METHOD_CLICKFINGER
*/
static const enum libinput_config_click_method click_method = LIBINPUT_CONFIG_CLICK_METHOD_BUTTON_AREAS;

/* You can choose between:
LIBINPUT_CONFIG_SEND_EVENTS_ENABLED
LIBINPUT_CONFIG_SEND_EVENTS_DISABLED
LIBINPUT_CONFIG_SEND_EVENTS_DISABLED_ON_EXTERNAL_MOUSE
*/
static const uint32_t send_events_mode = LIBINPUT_CONFIG_SEND_EVENTS_ENABLED;

/* You can choose between:
LIBINPUT_CONFIG_ACCEL_PROFILE_FLAT
LIBINPUT_CONFIG_ACCEL_PROFILE_ADAPTIVE
*/
/* mice: no acceleration (on the Mac LinearMouse's disableAcceleration) */
static const enum libinput_config_accel_profile accel_profile = LIBINPUT_CONFIG_ACCEL_PROFILE_FLAT;
/* touchpads and TrackPoints keep libinput's curve; flat makes TrackPoints crawl */
static const enum libinput_config_accel_profile accel_profile_builtin = LIBINPUT_CONFIG_ACCEL_PROFILE_ADAPTIVE;
/* pointer speed, -1.0 to 1.0, for mice and the TrackPoint (libinput's 0.0
 * felt slow; 0.3 is if anything quick on the TrackPoint) */
static const double accel_speed = 0.3;
/* other touchpads' speed (20-touchpad-speed.diff), on libinput's curve; the
 * ones in mac_touchpads below don't use it */
static const double accel_speed_touchpad = 0.8;
/* scroll distance per touchpad swipe: 1.0 is libinput's own, which scrolled
 * far too quickly, and 0.5 still did */
static const double scroll_factor = 0.25;
/* and per notch of a mouse's wheel, in every app (26-wheel-scroll.diff):
 * 1.0 is the usual distance */
static const double scroll_factor_wheel = 1.0;
/* unlocked, the lock screen slides up off the screen, its blurred wallpaper
 * with it, over the desktop (24-lock-slide.diff): how long that takes, in
 * milliseconds. 0: it goes at once */
static const int lock_slide_ms = 300;
/* apps with a scroll_factor of their own, by app id (23-app-scroll.diff).
 * foot: programs that take the mouse themselves (Claude Code, nvim) get one
 * wheel click per line height scrolled, and foot's own multiplier doesn't
 * apply to them, so 0.25 left them crawling. At the shell it does apply:
 * the shell's speed is this times foot.ini's multiplier (1.5 in all), so
 * change both to speed up only the programs. */
static const AppScroll app_scroll[] = {
	{ "foot", 1.0 },
};
/* Touchpads that move the pointer on macOS's own trackpad curve
 * (22-mac-accel.diff): slow, small movements go a short way, fast ones a
 * long way. libinput's curve with a high speed (0.8) moved small ones too
 * far and fast ones too little. Each: libinput's name for it, its
 * resolution in units per mm (EVIOCGABS; libinput doesn't report it), and
 * screen pixels per macOS point: a point is about 0.2 mm on a MacBook, so
 * 0.2 / the screen's mm per pixel. Raise that last number to go faster
 * everywhere, like macOS's tracking speed slider. */
static const MacTouchpad mac_touchpads[] = {
	/* ThinkPad T14 Gen 1: 12 units/mm; its 309 mm 1920px panel, 0.161 mm per
	 * px, is 1.24 px per point; 37% more, as that felt slow all along the curve */
	{ "Synaptics TM3471-020", 12, 1.7 },
};

/* You can choose between:
LIBINPUT_CONFIG_TAP_MAP_LRM -- 1/2/3 finger tap maps to left/right/middle
LIBINPUT_CONFIG_TAP_MAP_LMR -- 1/2/3 finger tap maps to left/middle/right
*/
static const enum libinput_config_tap_button_map button_map = LIBINPUT_CONFIG_TAP_MAP_LRM;

/* key definitions: Cmd on the Mac = Super here, which udev swaps
 * with left Alt on the laptop's keyboard so it sits where Cmd does. Not Alt itself: Firefox
 * (Alt+1..9, menus) and LazyVim (Alt+J/K) use it */
#define MODKEY WLR_MODIFIER_LOGO

/* helper for spawning shell commands in the pre dwm-5.0 fashion */
#define SHCMD(cmd) { .v = (const char*[]){ "/bin/sh", "-c", cmd, NULL } }

/* commands */
static const char *termcmd[] = { "foot", NULL };
/* Super+B / Super+E (dwmac cmd-b / cmd-e): Firefox, and the file manager,
 * Thunar (translucent in the wallpaper's colours, ~/.config/gtk-3.0) */
static const char *browsercmd[] = { "firefox", NULL };
static const char *filescmd[] = { "thunar", NULL };
/* rofi: app list with icons, in the bar's colours; its look is
 * ~/.config/rofi/config.rasi, the blur and corners come from
 * patches/08-layerfx.diff. A toggle: dwl takes Super+Space before rofi
 * sees it, so pressed again while rofi (or any rofi menu: Settings, Wi-Fi)
 * is open, it closes it instead of starting another */
#define MENUCMD SHCMD("pkill -x -u \"$(id -u)\" rofi || exec rofi -show apps")
/* ~/.local/bin/lock: hyprlock in the wallpaper's colours */
static const char *lockcmd[] = { "lock", NULL };

/* media keys: on the Mac the OS handles these, here we do; the bar picks up
 * volume changes on its own (pactl subscribe in dwl-status) */
static const char *volup[]    = { "wpctl", "set-volume", "-l", "1.0", "@DEFAULT_AUDIO_SINK@", "5%+", NULL };
static const char *voldown[]  = { "wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", "5%-", NULL };
static const char *volmute[]  = { "wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle", NULL };
static const char *micmute[]  = { "wpctl", "set-mute", "@DEFAULT_AUDIO_SOURCE@", "toggle", NULL };
static const char *lightup[]  = { "brightnessctl", "-q", "set", "5%+", NULL };
static const char *lightdown[]= { "brightnessctl", "-q", "set", "5%-", NULL };

/* Keys are matched by their unshifted symbol too, so Shift bindings use
 * XKB_KEY_1, XKB_KEY_minus etc. whatever the layout puts on Shift. */
static const Key keys[] = {
	/* modifier                  key                  function          argument */

	/* ---- dwmac.toml [mode.main.binding], one for one ---- */
	/* cmd-enter: terminal */
	{ MODKEY,                    XKB_KEY_Return,      spawn,            {.v = termcmd} },
	/* cmd-b / cmd-e: Firefox / file manager, a new window here */
	{ MODKEY,                    XKB_KEY_b,           spawn,            {.v = browsercmd} },
	{ MODKEY,                    XKB_KEY_e,           spawn,            {.v = filescmd} },
	/* cmd-q: close focused window */
	{ MODKEY,                    XKB_KEY_q,           killclient,       {0} },
	/* cmd-j / cmd-k: focus next / prev. Unlike dwmac these wrap around
	 * (dwl's own focusstack): past the last window back to the first */
	{ MODKEY,                    XKB_KEY_j,           focusstack,       {.i = +1} },
	{ MODKEY,                    XKB_KEY_k,           focusstack,       {.i = -1} },
	/* cmd-h / cmd-l: mfact -0.05 / +0.05 */
	{ MODKEY,                    XKB_KEY_h,           setmfact,         {.f = -0.05f} },
	{ MODKEY,                    XKB_KEY_l,           setmfact,         {.f = +0.05f} },
	/* cmd-shift-enter: move-node-to-master */
	{ MODKEY|WLR_MODIFIER_SHIFT, XKB_KEY_Return,      tomaster,         {0} },
	/* cmd-shift-j / cmd-shift-k: swap next / prev */
	{ MODKEY|WLR_MODIFIER_SHIFT, XKB_KEY_j,           swapstack,        {.i = +1} },
	{ MODKEY|WLR_MODIFIER_SHIFT, XKB_KEY_k,           swapstack,        {.i = -1} },
	/* cmd-shift-h / cmd-shift-l: move left / right (floating windows, 50px) */
	{ MODKEY|WLR_MODIFIER_SHIFT, XKB_KEY_h,           movefloat,        {.i = -50} },
	{ MODKEY|WLR_MODIFIER_SHIFT, XKB_KEY_l,           movefloat,        {.i = +50} },
	/* cmd-shift-minus / cmd-shift-equal: resize smart -50 / +50 (floating windows) */
	{ MODKEY|WLR_MODIFIER_SHIFT, XKB_KEY_minus,       resizefloat,      {.i = -50} },
	{ MODKEY|WLR_MODIFIER_SHIFT, XKB_KEY_equal,       resizefloat,      {.i = +50} },
	/* cmd-1..0: workspace 1..10; cmd-shift-1..0: move window there and follow.
	 * 9 is the laptop's screen when docked (home_tag) */
	{ MODKEY,                    XKB_KEY_1,           view,             {.ui = 1 << 0} },
	{ MODKEY,                    XKB_KEY_2,           view,             {.ui = 1 << 1} },
	{ MODKEY,                    XKB_KEY_3,           view,             {.ui = 1 << 2} },
	{ MODKEY,                    XKB_KEY_4,           view,             {.ui = 1 << 3} },
	{ MODKEY,                    XKB_KEY_5,           view,             {.ui = 1 << 4} },
	{ MODKEY,                    XKB_KEY_6,           view,             {.ui = 1 << 5} },
	{ MODKEY,                    XKB_KEY_7,           view,             {.ui = 1 << 6} },
	{ MODKEY,                    XKB_KEY_8,           view,             {.ui = 1 << 7} },
	{ MODKEY,                    XKB_KEY_9,           view,             {.ui = 1 << 8} },
	{ MODKEY,                    XKB_KEY_0,           view,             {.ui = 1 << 9} },
	{ MODKEY|WLR_MODIFIER_SHIFT, XKB_KEY_1,           tagview,          {.ui = 1 << 0} },
	{ MODKEY|WLR_MODIFIER_SHIFT, XKB_KEY_2,           tagview,          {.ui = 1 << 1} },
	{ MODKEY|WLR_MODIFIER_SHIFT, XKB_KEY_3,           tagview,          {.ui = 1 << 2} },
	{ MODKEY|WLR_MODIFIER_SHIFT, XKB_KEY_4,           tagview,          {.ui = 1 << 3} },
	{ MODKEY|WLR_MODIFIER_SHIFT, XKB_KEY_5,           tagview,          {.ui = 1 << 4} },
	{ MODKEY|WLR_MODIFIER_SHIFT, XKB_KEY_6,           tagview,          {.ui = 1 << 5} },
	{ MODKEY|WLR_MODIFIER_SHIFT, XKB_KEY_7,           tagview,          {.ui = 1 << 6} },
	{ MODKEY|WLR_MODIFIER_SHIFT, XKB_KEY_8,           tagview,          {.ui = 1 << 7} },
	{ MODKEY|WLR_MODIFIER_SHIFT, XKB_KEY_9,           tagview,          {.ui = 1 << 8} },
	{ MODKEY|WLR_MODIFIER_SHIFT, XKB_KEY_0,           tagview,          {.ui = 1 << 9} },

	/* ---- not in dwmac: things macOS gives you for free ---- */
	/* launcher, where Spotlight is (Cmd+Space) */
	{ MODKEY,                    XKB_KEY_space,       spawn,            MENUCMD },
	/* other monitor: dwl keeps tags per monitor, dwmac pins workspaces to monitors */
	{ MODKEY,                    XKB_KEY_comma,       focusmon,         {.i = WLR_DIRECTION_LEFT} },
	{ MODKEY,                    XKB_KEY_period,      focusmon,         {.i = WLR_DIRECTION_RIGHT} },
	{ MODKEY|WLR_MODIFIER_SHIFT, XKB_KEY_comma,       tagmon,           {.i = WLR_DIRECTION_LEFT} },
	{ MODKEY|WLR_MODIFIER_SHIFT, XKB_KEY_period,      tagmon,           {.i = WLR_DIRECTION_RIGHT} },
	/* log out of dwl */
	{ MODKEY|WLR_MODIFIER_SHIFT, XKB_KEY_q,           quit,             {0} },
	/* lock the screen (Mac: Ctrl+Cmd+Q); closing the lid locks too */
	{ MODKEY|WLR_MODIFIER_CTRL,  XKB_KEY_q,           spawn,            {.v = lockcmd} },
	/* media keys */
	{ 0,         XKB_KEY_XF86AudioRaiseVolume,        spawn,            {.v = volup} },
	{ 0,         XKB_KEY_XF86AudioLowerVolume,        spawn,            {.v = voldown} },
	{ 0,         XKB_KEY_XF86AudioMute,               spawn,            {.v = volmute} },
	{ 0,         XKB_KEY_XF86AudioMicMute,            spawn,            {.v = micmute} },
	{ 0,         XKB_KEY_XF86MonBrightnessUp,         spawn,            {.v = lightup} },
	{ 0,         XKB_KEY_XF86MonBrightnessDown,       spawn,            {.v = lightdown} },
	/* screenshots to ~/Pictures (Mac: Cmd+Shift+3 / Cmd+Shift+4); slurp
	 * picks the area, Escape cancels */
	{ 0,                         XKB_KEY_Print,       spawn,            SHCMD("mkdir -p ~/Pictures && grim ~/Pictures/$(date +%Y-%m-%d_%H%M%S).png") },
	{ WLR_MODIFIER_SHIFT,        XKB_KEY_Print,       spawn,            SHCMD("g=$(slurp) && mkdir -p ~/Pictures && grim -g \"$g\" ~/Pictures/$(date +%Y-%m-%d_%H%M%S).png") },

	/* Ctrl-Alt-Backspace and Ctrl-Alt-Fx used to be handled by X server */
	{ WLR_MODIFIER_CTRL|WLR_MODIFIER_ALT,XKB_KEY_BackSpace, quit, {0} },
	/* Ctrl-Alt-Fx is used to switch to another VT, if you don't know what a VT is
	 * do not remove them.
	 */
#define CHVT(n) { WLR_MODIFIER_CTRL|WLR_MODIFIER_ALT,XKB_KEY_F##n, chvt, {.ui = (n)} }
	CHVT(1), CHVT(2), CHVT(3), CHVT(4), CHVT(5), CHVT(6),
	CHVT(7), CHVT(8), CHVT(9), CHVT(10), CHVT(11), CHVT(12),
};

static const Button buttons[] = {
	/* click       modifier  button      function        argument */
	{ ClkTagBar,   0,        BTN_LEFT,   view,           {0} }, /* sketchybar click_script; {0}: the tag clicked */
	{ ClkClient,   MODKEY,   BTN_LEFT,   moveresize,     {.ui = CurMove} },
	{ ClkClient,   MODKEY,   BTN_RIGHT,  moveresize,     {.ui = CurResize} },
};

static const Axis axes[] = {
	{ 0, 0, NULL, {0} },
	/* does nothing, but the array cannot be empty */
};
