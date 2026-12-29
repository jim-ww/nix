{
  pkgs,
  lib,
  wl,
  base16,
  term,
  browser,
  logoutCmd,
}:
let
  cCmd = args: "CMD(${lib.concatMapStringsSep ", " builtins.toJSON args})";

  inherit (wl)
    screenshot
    screenshotFull
    fileManager
    resourceMonitor
    passwords
    bookmarks
    clipboard
    kaomoji
    notes
    notesAll
    projects
    projectsAgent
    launcher
    audioOutputSelect
    screenlock
    volumeUp
    volumeDown
    volumeMute
    brightnessUp
    brightnessDown
    ;

  calculator = [ (lib.getExe wl.calculator) ];
  translator = [ (lib.getExe wl.translator) ];

  screenOn = [
    (lib.getExe' pkgs.wlopm "wlopm")
    "--on"
    "*"
  ];
  screenOff = [
    (lib.getExe' pkgs.wlopm "wlopm")
    "--off"
    "*"
  ];

  effects = true;

  layout = "btrtile";

  layoutIndex =
    {
      tile = 0;
      floating = 1;
      monocle = 2;
      btrtile = 3;
    }
    .${layout};

  configH = ''
    #define COLOR(hex)    { ((hex >> 24) & 0xFF) / 255.0f, \
                            ((hex >> 16) & 0xFF) / 255.0f, \
                            ((hex >> 8) & 0xFF) / 255.0f, \
                            (hex & 0xFF) / 255.0f }

    static const int sloppyfocus               = 1;
    static const int bypass_surface_visibility = 0;
    static const unsigned int borderpx         = 3;
    static const unsigned int snap             = 32;
    static const unsigned int gappx            = 4;
    static int gaps                            = 1;
    static const int smartgaps                 = 1;
    static const int smartborders              = 1;
    static const float resize_factor           = 0.0004f;
    static const uint32_t resize_interval_ms   = 25;
    static int enableautoswallow               = 1;
    static float swallowborder                 = 1.0f;

    enum Direction { DIR_LEFT, DIR_RIGHT, DIR_UP, DIR_DOWN };
    static const float rootcolor[]             = COLOR(0x${base16.base00}ff);
    static const float bordercolor[]           = COLOR(0x${base16.base03}ff);
    static const float focuscolor[]            = COLOR(0x${base16.base0C}ff);
    static const float urgentcolor[]           = COLOR(0x${base16.base08}ff);
    static const float fullscreen_bg[]         = {0.0f, 0.0f, 0.0f, 1.0f};

    ${lib.optionalString effects ''
      static const int opacity = 0;
      static const float opacity_inactive = 0.5;
      static const float opacity_active = 1.0;

      static const int shadow = 1;
      static const int shadow_only_floating = 0;
      static const float shadow_color[4] = COLOR(0x000000aa);
      static const float shadow_color_focus[4] = COLOR(0x000000aa);
      static const int shadow_blur_sigma = 15;
      static const int shadow_blur_sigma_focus = 15;
      static const char *const shadow_ignore_list[] = { NULL };

      static const int corner_radius = 10;
      static const int corner_radius_inner = 9;
      static const int corner_radius_only_floating = 0;
    ''}

    #define TAGCOUNT (10)

    static int log_level = WLR_ERROR;

    static const Rule rules[] = {
        /* app_id             title       tags mask     isfloating   isterm   noswallow   monitor */
        { "foot",             NULL,       0,            0,           1,           0,          -1 },
        { NULL,               "term-float", 0,            1,           -1 },
    };

    static const Layout layouts[] = {
        { "[]=",      tile },
        { "><>",      NULL },
        { "[M]",      monocle },
        { "|w|",      btrtile },
    };

    static const MonitorRule monrules[] = {
        { NULL,       0.55f, 1,      1,    &layouts[${toString layoutIndex}], WL_OUTPUT_TRANSFORM_NORMAL,   -1,  -1 },
    };

    static const struct xkb_rule_names xkb_rules = {
        .layout = "us,ru",
        .options = "grp:win_space_toggle",
    };

    static const int repeat_rate = 25;
    static const int repeat_delay = 600;

    static const int tap_to_click = 1;
    static const int tap_and_drag = 1;
    static const int drag_lock = 1;
    static const int natural_scrolling = 0;
    static const int disable_while_typing = 1;
    static const int left_handed = 0;
    static const int middle_button_emulation = 0;
    static const enum libinput_config_scroll_method scroll_method = LIBINPUT_CONFIG_SCROLL_2FG;
    static const enum libinput_config_click_method click_method = LIBINPUT_CONFIG_CLICK_METHOD_BUTTON_AREAS;
    static const uint32_t send_events_mode = LIBINPUT_CONFIG_SEND_EVENTS_ENABLED;
    static const enum libinput_config_accel_profile accel_profile = LIBINPUT_CONFIG_ACCEL_PROFILE_FLAT;
    static const double accel_speed = 0.0;
    static const enum libinput_config_tap_button_map button_map = LIBINPUT_CONFIG_TAP_MAP_LRM;

    #define MODKEY WLR_MODIFIER_LOGO
    #define SHIFT  WLR_MODIFIER_SHIFT
    #define ALT    WLR_MODIFIER_ALT
    #define CTRL   WLR_MODIFIER_CTRL

    #define CMD(...) { .v = (const char*[]){ __VA_ARGS__, NULL } }

    #define TAGKEYS(KEY,TAG) \
        { MODKEY,       KEY, view,       {.ui = 1 << TAG} }, \
        { MODKEY|CTRL,  KEY, toggleview, {.ui = 1 << TAG} }, \
        { MODKEY|SHIFT, KEY, tag,        {.ui = 1 << TAG} }, \
        { MODKEY|CTRL|SHIFT, KEY, toggletag, {.ui = 1 << TAG} }

    static const Key keys[] = {
        { MODKEY,       XKB_KEY_c,          killclient,       {0} },
        { MODKEY|SHIFT, XKB_KEY_m,          spawn,            ${
          cCmd [
            "sh"
            "-c"
            logoutCmd
          ]
        } },
        { MODKEY|SHIFT, XKB_KEY_t,          quit,             {0} },
        { MODKEY,       XKB_KEY_v,          togglefloating,   {0} },
        { MODKEY|SHIFT, XKB_KEY_f,          togglefullscreen, {0} },
        { MODKEY,       XKB_KEY_Escape,     toggletouchpad,   {0} },

        { MODKEY,       XKB_KEY_Left,       focusdir,         {.ui = 0} },
        { MODKEY,       XKB_KEY_Right,      focusdir,         {.ui = 1} },
        { MODKEY,       XKB_KEY_Up,         focusdir,         {.ui = 2} },
        { MODKEY,       XKB_KEY_Down,       focusdir,         {.ui = 3} },

        { MODKEY,       XKB_KEY_Return,     zoom,             {0} },
        { MODKEY|SHIFT, XKB_KEY_Return,     togglenmaster,    {0} },

        { MODKEY,       XKB_KEY_g,          setlayout,        {.v = &layouts[0]} },
        { MODKEY,       XKB_KEY_n,          setlayout,        {.v = &layouts[3]} },

        { MODKEY|SHIFT, XKB_KEY_Up,         swapclients,      {.ui = DIR_UP} },
        { MODKEY|SHIFT, XKB_KEY_Down,       swapclients,      {.ui = DIR_DOWN} },
        { MODKEY|SHIFT, XKB_KEY_Left,      swapclients,      {.ui = DIR_LEFT} },
        { MODKEY|SHIFT, XKB_KEY_Right,     swapclients,      {.ui = DIR_RIGHT} },

        { MODKEY|CTRL,  XKB_KEY_Left,       setratio_h,       {.f = -0.025f} },
        { MODKEY|CTRL,  XKB_KEY_Right,      setratio_h,       {.f = +0.025f} },
        { MODKEY|CTRL,  XKB_KEY_Up,         setratio_v,       {.f = -0.025f} },
        { MODKEY|CTRL,  XKB_KEY_Down,       setratio_v,       {.f = +0.025f} },

        { MODKEY,       XKB_KEY_q,          spawn,            ${cCmd [ term ]} },
        { MODKEY|SHIFT, XKB_KEY_q,          spawn,            CMD("sh", "-c", "nix-shell -p st fish --run 'st fish'") },
        { MODKEY,       XKB_KEY_y,          spawn,            CMD("foot", "--title=term-float") },

        ${lib.optionalString (translator != null) ''
          { MODKEY,       XKB_KEY_t,          spawn,            ${cCmd translator} },
        ''}

        { MODKEY,       XKB_KEY_e,          spawn,            ${cCmd fileManager} },
        { MODKEY,       XKB_KEY_f,          spawn,            ${cCmd [ browser ]} },
        { MODKEY,       XKB_KEY_s,          spawn,            ${
          cCmd [
            term
            "rmpc"
            "--clean"
          ]
        } },
        { MODKEY|SHIFT, XKB_KEY_a,          spawn,            ${cCmd resourceMonitor} },
        { MODKEY,       XKB_KEY_w,          spawn,            ${
          cCmd [ (lib.getExe wl.wallpaperSelector) ]
        } },
        { MODKEY|SHIFT, XKB_KEY_w,          spawn,            ${cCmd [ (lib.getExe wl.wallpaper) ]} },

        { MODKEY,       XKB_KEY_b,          spawn,            ${cCmd passwords} },
        { MODKEY,       XKB_KEY_k,          spawn,            ${cCmd calculator} },
        { MODKEY|SHIFT, XKB_KEY_b,          spawn,            ${cCmd bookmarks} },
        { MODKEY,       XKB_KEY_j,          spawn,            ${cCmd [ (lib.getExe kaomoji) ]} },
        { MODKEY,       XKB_KEY_x,          spawn,            ${cCmd notes} },
        { MODKEY|SHIFT, XKB_KEY_x,          spawn,            ${cCmd notesAll} },
        { MODKEY,       XKB_KEY_d,          spawn,            ${cCmd projects} },
        { MODKEY|SHIFT, XKB_KEY_d,          spawn,            ${cCmd projectsAgent} },
        { MODKEY,       XKB_KEY_z,          spawn,            ${
          cCmd [
            term
            "kage"
          ]
        } },
        { MODKEY,       XKB_KEY_p,          spawn,            ${cCmd audioOutputSelect} },
        { MODKEY,       XKB_KEY_r,          spawn,            ${cCmd [ (lib.getExe launcher) ]} },
        { MODKEY,       XKB_KEY_l,          spawn,            ${cCmd screenlock} },
        { MODKEY|SHIFT, XKB_KEY_c,          spawn,            ${cCmd clipboard} },
        { 0,             XKB_KEY_Print,      spawn,            ${cCmd screenshot} },
        { MODKEY,        XKB_KEY_Print,      spawn,            ${cCmd screenshotFull} },
        { SHIFT,         XKB_KEY_Print,      spawn,            ${cCmd [ (lib.getExe wl.record) ]} },

        ${lib.optionalString (screenOn != null) ''
          { MODKEY,       XKB_KEY_F1,         spawn,            ${cCmd screenOn} },
        ''}

        ${lib.optionalString (screenOff != null) ''
          { MODKEY,       XKB_KEY_F2,         spawn,            ${cCmd screenOff} },
        ''}

        { LOCKED, XKB_KEY_XF86AudioRaiseVolume,  spawn,       ${cCmd volumeUp} },
        { LOCKED, XKB_KEY_XF86AudioLowerVolume,  spawn,       ${cCmd volumeDown} },
        { LOCKED, XKB_KEY_XF86AudioMute,         spawn,       ${cCmd volumeMute} },

        { LOCKED, XKB_KEY_XF86AudioPlay,         spawn,       CMD("mpc", "toggle") },
        { LOCKED, XKB_KEY_XF86AudioPause,        spawn,       CMD("mpc", "pause") },
        { LOCKED, XKB_KEY_XF86AudioNext,         spawn,       CMD("mpc", "next") },
        { LOCKED, XKB_KEY_XF86AudioPrev,         spawn,       CMD("mpc", "prev") },

        { LOCKED, XKB_KEY_XF86MonBrightnessUp,   spawn,       ${cCmd brightnessUp} },
        { LOCKED, XKB_KEY_XF86MonBrightnessDown, spawn,       ${cCmd brightnessDown} },

        TAGKEYS( XKB_KEY_1, 0),
        TAGKEYS( XKB_KEY_2, 1),
        TAGKEYS( XKB_KEY_3, 2),
        TAGKEYS( XKB_KEY_4, 3),
        TAGKEYS( XKB_KEY_5, 4),
        TAGKEYS( XKB_KEY_6, 5),
        TAGKEYS( XKB_KEY_7, 6),
        TAGKEYS( XKB_KEY_8, 7),
        TAGKEYS( XKB_KEY_9, 8),

        { MODKEY,       XKB_KEY_0, view, {.ui = ~0} },
        { MODKEY|SHIFT, XKB_KEY_0, tag,  {.ui = ~0} },

        { CTRL|ALT, XKB_KEY_Terminate_Server, spawn, ${
          cCmd [
            "sh"
            "-c"
            logoutCmd
          ]
        } },

    #define CHVT(n) { CTRL|ALT, XKB_KEY_XF86Switch_VT_##n, chvt, {.ui = (n)} }
        CHVT(1), CHVT(2), CHVT(3), CHVT(4), CHVT(5), CHVT(6),
        CHVT(7), CHVT(8), CHVT(9), CHVT(10), CHVT(11), CHVT(12),
    };

    static const Axis axes[] = {
        { 0, AxisUp, NULL, {0} },
    };

    static const Button buttons[] = {
        { MODKEY, BTN_LEFT,   moveresize,     {.ui = CurMove} },
        { MODKEY, BTN_MIDDLE, togglefloating, {0} },
        { MODKEY, BTN_RIGHT,  moveresize,     {.ui = CurResize} },
        { MODKEY|SHIFT, BTN_MIDDLE, moveresize, {.ui = Curmfact} },
    };
  '';
in
(pkgs.dwl.override { inherit configH; }).overrideAttrs (old: {
  buildInputs =
    (old.buildInputs or [ ])
    ++ lib.optionals effects [
      pkgs.scenefx
      pkgs.libGL
    ];

  patches =
    (old.patches or [ ])
    ++ [
      ./keybindings.patch
      ./gaps.patch
      ./ipc.patch
      ./btrtile.patch
      ./autotile-spawn.patch
      ./btrtile-smartgaps.patch
      ./alwayscenter.patch
      ./focusdir.patch
      ./swallow.patch
    ]
    ++ lib.optionals effects [
      ./scenefx.patch
      ./smartcorners.patch
    ]
    ++ [
      ./smartborders.patch
      ./togglenmaster.patch
      ./dragmfact.patch
      ./grab-no-refocus.patch
      ./swapclients-btrtile-toggle.patch
      ./floatcenter.patch
      ./cursor-warp-focus.patch
      ./toggletouchpad.patch
      ./tiled-ignore-sizehints.patch
      ./security-context.patch
    ]
    ++ lib.optionals effects [
      ./scenefx-unmap.patch
    ];
})
