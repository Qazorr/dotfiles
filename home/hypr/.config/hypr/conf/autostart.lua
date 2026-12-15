hl.on("hyprland.start", function()
	-- Absolute path: this doesn't source ~/.zshrc.
	hl.exec_cmd(os.getenv("HOME") .. "/.local/bin/dms-start")

	-- Applies ~/.config/hypr/screenshare.conf while anything is capturing, and
	-- is what lets `screenshare status` answer at all.
	hl.exec_cmd("screenshare watch")

	-- hyprmoncfgd applies the monitor profile that matches what's plugged in,
	-- and follows hotplug and the lid. Restarted, not just started, so it
	-- talks to this Hyprland instance and not one from an earlier login.
	hl.exec_cmd("systemctl --user import-environment HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY && systemctl --user restart hyprmoncfgd")

	-- GalaxyBudsClient behind the bus filter that keeps its D-Bus service (and
	-- the DMS galaxyBuds plugin) alive; exits quietly when it isn't installed.
	hl.exec_cmd("galaxybuds /StartMinimized")

	-- Hyprland doesn't run /etc/xdg/autostart, and the DMS plugin only talks
	-- to an already-running daemon.
	hl.exec_cmd("/usr/bin/kdeconnectd")
end)
