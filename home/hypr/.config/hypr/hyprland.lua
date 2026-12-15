require("conf.environment")
require("conf.autostart")
require("conf.input")
require("conf.gestures")
-- Before conf/general and conf/decoration, so their values win over DMS's.
require("dms.layout")
require("conf.general")
require("conf.decoration")
require("conf.animations")
require("conf.workspaces")
require("conf.windowrules")
require("conf.keybindings")

-- After conf/, so the theme and anything edited in DMS settings win.
require("dms.colors")
require("dms.background")
require("conf.outline")
require("dms.binds-user")
require("dms.windowrules")

-- Machine-local, last so it wins.
require("conf.local")
require("dms.input")
require("dms.cursor")

-- Monitors: hyprmoncfg's generated rules for the active profile (profiles in
-- ~/.config/hyprmoncfg). Must stay the last line: `hyprmoncfg doctor` checks it,
-- and hyprmoncfg appends its own copy here if it isn't.

-- Added by hyprmoncfg: its generated monitor rules load last, so nothing before this can override the applied layout.
do local path = (os.getenv("XDG_CONFIG_HOME") or os.getenv("HOME") .. "/.config") .. "/hypr/hyprmoncfg-monitors.lua"; local file = io.open(path, "r"); if file then file:close(); dofile(path) end end
