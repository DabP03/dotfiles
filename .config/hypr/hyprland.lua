-- Variables
local hostname = require("lua.scripts").getHostname()
local terminal = "ghostty"
local fileManager = "dolphin"
local menu = "vicinae toggle"
local webBrowser = "zen-browser"

-- Monitor
if hostname == "desktop" then
	hl.monitor({
		output = "DP-2",
		mode = "2560x1440@144",
		position = "0x0",
		scale = "1",
	})

	hl.monitor({
		output = "HDMI-A-2",
		mode = "1920x1080@60",
		position = "-1920x0",
		scale = "1",
	})
else
	hl.monitor({
		output = "eDP-1",
		mode = "1920x1080@60",
		position = "0x0",
		scale = "1",
	})

	hl.monitor({
		output = "",
		mode = "1920x1080@60",
		position = "-1920x0",
		scale = "1",
		mirror = "eDP-1",
	})
end

-- Enviroment Variables
hl.env("HYPRCURSOR_THEME", "Bibata-Modern-Catppuccin-Frappe")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("XCURSOR_SIZE", "24")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")
if hostname == "desktop" then
	hl.env("XDG_MENU_PREFIX", "arch-")
end

-- On Start
-- require("lua.scripts").randomiseWallpaper(1800000)
hl.on("hyprland.start", function()
	hl.exec_cmd(
		"dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP HYPRLAND_INSTANCE_SIGNATURE XDG_SESSION_TYPE"
	)
	hl.exec_cmd("systemctl --user start hyprland-session.target")
	hl.exec_cmd("awww-daemon")
	hl.exec_cmd("rabarbar -d")
	hl.exec_cmd("wl-paste --type text --watch cliphist")
	hl.exec_cmd("wl-paste --type image --watch cliphist")
	hl.exec_cmd("gnome-keyring-daemon --start --components=pkcs11,secrets,ssh")
	hl.exec_cmd("systemctl --user start hyprpolkitagent")
	hl.exec_cmd("vicinae server")
	hl.exec_cmd("gsettings set org.gnome.desktop.interface cursor-theme 'Bibata-Modern-Catppuccin-Frappe'")
	hl.exec_cmd("easyeffects -w")
	hl.exec_cmd("syncthing")
	hl.exec_cmd("keepassxc --minimized")
	hl.exec_cmd("solaar --window=hide")
	hl.exec_cmd(
		"sh -c 'sleep 10 && gpu-screen-recorder -w screen -c mp4 -f 60 -a $(pactl get-default-sink).monitor -a $(pactl get-default-source) -r 30 -o ~/Videos/ScreenRecordings -sc ~/.config/hypr/lua/gsr-notify.sh'"
	)
end)

-- General Config
hl.config({
	general = {
		gaps_in = 4,
		gaps_out = 4,
		border_size = 2,
		col = {
			active_border = "rgb(ef9f76)",
			inactive_border = "rgb(292c3c)",
		},
		resize_on_border = false,
		hover_icon_on_border = true,
		allow_tearing = false,
		layout = "scrolling",
	},
})

-- Colors and decorations
hl.config({
	decoration = {
		rounding = 16,
		rounding_power = 2,
		active_opacity = 1.0,
		inactive_opacity = 1.0,
		shadow = {
			enabled = false,
		},
		blur = {
			enabled = false,
		},
		wobble = {
			enabled = true,
		},
		motion_blur = {
			enabled = true,
		},
	},
	group = {
		col = {
			border_active = "rgb(ef9f76)",
			border_inactive = "rgb(303446)",
		},
		groupbar = {
			render_titles = false,
			rounding = 2,
			indicator_height = 2,
			col = {
				active = "rgb(ef9f76)",
				inactive = "rgb(303446)",
			},
		},
	},
})

-- Dwindle
hl.config({
	dwindle = {
		preserve_split = true,
	},
})

-- Master
hl.config({
	master = {
		new_status = "master",
	},
})

-- Scrolling
hl.config({
	scrolling = {
		fullscreen_on_one_column = false,
		focus_fit_method = 0,
		column_width = "0.667",
	},
})

-- Misc
hl.config({
	misc = {
		force_default_wallpaper = -1,
		disable_hyprland_logo = false,
	},
})

-- Input
hl.config({
	input = {
		kb_layout = "pl",
		kb_variant = "",
		kb_model = "",
		kb_options = "caps:escape",
		kb_rules = "",
		follow_mouse = 1,
		repeat_rate = 35,
		repeat_delay = 200,
		touchpad = {
			natural_scroll = true,
		},
	},
})

-- Mouse/Touchpad
if hostname == "desktop" then
	hl.config({
		input = {
			accel_profile = "flat",
			sensitivity = 0,
		},
	})
else
	hl.config({
		input = {
			accel_profile = "adaptive",
			sensitivity = 0.2,
		},
	})
end

-- Workspaces
hl.workspace_rule({ workspace = "spacial:shadowrealm", persistent = true, default = false })
if hostname == "desktop" then
	for i = 1, 10 do
		hl.workspace_rule({ workspace = tostring(i), monitor = "DP-2" })
		hl.workspace_rule({ workspace = tostring(i + 10), monitor = "HDMI-A-2" })
	end
else
	for i = 1, 10 do
		hl.workspace_rule({ workspace = tostring(i), monitor = "eDP-1" })
	end
end

-- Animations
hl.config({
	animations = {
		enabled = true,
	},
})

hl.curve("easeOutQuint", { type = "bezier", points = { { 0.23, 1 }, { 0.32, 1 } } })
hl.curve("easeInOutCubic", { type = "bezier", points = { { 0.65, 0.05 }, { 0.36, 1 } } })
hl.curve("linear", { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })
hl.curve("almostLinear", { type = "bezier", points = { { 0.5, 0.5 }, { 0.75, 1 } } })
hl.curve("quick", { type = "bezier", points = { { 0.15, 0 }, { 0.1, 1 } } })

hl.animation({ leaf = "global", enabled = true, speed = 10, bezier = "default" })
hl.animation({ leaf = "border", enabled = true, speed = 5.39, bezier = "easeOutQuint" })
hl.animation({ leaf = "windows", enabled = true, speed = 4.79, bezier = "easeOutQuint" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 4.1, bezier = "easeOutQuint", style = "popin 87%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 1.49, bezier = "linear", style = "popin 87%" })
hl.animation({ leaf = "fadeIn", enabled = true, speed = 1.73, bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut", enabled = true, speed = 1.46, bezier = "almostLinear" })
hl.animation({ leaf = "fade", enabled = true, speed = 3.03, bezier = "quick" })
hl.animation({ leaf = "layers", enabled = true, speed = 3.81, bezier = "easeOutQuint" })
hl.animation({ leaf = "layersIn", enabled = true, speed = 4, bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "layersOut", enabled = true, speed = 1.5, bezier = "linear", style = "fade" })
hl.animation({ leaf = "fadeLayersIn", enabled = true, speed = 1.79, bezier = "almostLinear" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 1.39, bezier = "almostLinear" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 1.94, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesIn", enabled = true, speed = 4.8, bezier = "easeOutQuint", style = "slide" })
hl.animation({ leaf = "workspacesOut", enabled = true, speed = 4.8, bezier = "easeOutQuint", style = "slide" })
hl.animation({ leaf = "zoomFactor", enabled = true, speed = 7, bezier = "quick" })

-- Shortcuts
local mainMod = "SUPER"

hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(fileManager, { float = false }))
hl.bind(mainMod .. " + SHIFT + E", hl.dsp.exec_cmd(fileManager))
hl.bind(mainMod .. " + W", hl.dsp.exec_cmd(webBrowser))
hl.bind(mainMod .. " + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + Q", hl.dsp.window.close())
hl.bind(mainMod .. " + R", hl.dsp.exec_cmd(menu))
hl.bind(mainMod .. " + P", hl.dsp.layout("promote"))
hl.bind(mainMod .. " + F", hl.dsp.window.fullscreen({ action = "toggle" }))
hl.bind(mainMod .. " + C", hl.dsp.layout("fit expand"))

-- Laptop only: toggle external display mirror/extend (see lua/scripts.lua)
if hostname ~= "desktop" then
	hl.bind(mainMod .. " + SHIFT + P", require("lua.scripts").toggleMirror)
end
hl.bind(mainMod .. " + CTRL + SHIFT + S", hl.dsp.exec_cmd("pkill -SIGUSR1 -f gpu-screen-recorder"))

hl.bind(mainMod .. " + SHIFT + W", hl.dsp.exec_cmd("rabarbar ipc call wallpaperPicker toggle"))

hl.bind(mainMod .. " + Left", hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + Down", hl.dsp.focus({ direction = "down" }))
hl.bind(mainMod .. " + Up", hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + Right", hl.dsp.focus({ direction = "right" }))

hl.bind(mainMod .. " + H", hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + J", hl.dsp.focus({ direction = "down" }))
hl.bind(mainMod .. " + K", hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + L", hl.dsp.focus({ direction = "right" }))

hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + mouse_up", hl.dsp.focus({ direction = "right" }))

for i = 1, 10 do
	local key = i % 10 -- 10 maps to key 0
	hl.bind(mainMod .. " + " .. key, hl.dsp.focus({ workspace = i }))
	hl.bind(mainMod .. " + CTRL + " .. key, hl.dsp.focus({ workspace = i + 10 }))
	hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
	hl.bind(mainMod .. " + CTRL + SHIFT + " .. key, hl.dsp.window.move({ workspace = i + 10 }))
end

hl.bind(mainMod .. " + CTRL + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + CTRL + mouse_up", hl.dsp.focus({ workspace = "e-1" }))

hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

hl.bind(
	"XF86AudioRaiseVolume",
	hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"),
	{ locked = true, repeating = true }
)
hl.bind(
	"XF86AudioLowerVolume",
	hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),
	{ locked = true, repeating = true }
)
hl.bind(
	"XF86AudioMute",
	hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),
	{ locked = true, repeating = true }
)
hl.bind(
	"XF86AudioMicMute",
	hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),
	{ locked = true, repeating = true }
)
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"), { locked = true, repeating = true })

hl.bind(
	mainMod .. " + F1",
	hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),
	{ locked = true, repeating = true }
)
hl.bind(
	mainMod .. " + F2",
	hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),
	{ locked = true, repeating = true }
)
hl.bind(
	mainMod .. " + F3",
	hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"),
	{ locked = true, repeating = true }
)

hl.bind(
	mainMod .. " + SHIFT + F1",
	hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),
	{ locked = true, repeating = true }
)
hl.bind(
	mainMod .. " + SHIFT + F2",
	hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SOURCE@ 5%-"),
	{ locked = true, repeating = true }
)
hl.bind(
	mainMod .. " + SHIFT + F3",
	hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SOURCE@ 5%+"),
	{ locked = true, repeating = true }
)
hl.bind(mainMod .. " + F5", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"), { locked = true, repeating = true })
hl.bind(mainMod .. " + F6", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"), { locked = true, repeating = true })

local media = require("lua.playerctl")
hl.bind(mainMod .. " + F9", media.play_pause, { locked = true })
hl.bind(mainMod .. " + F10", media.previous, { locked = true })
hl.bind(mainMod .. " + F11", media.next, { locked = true })
hl.bind(mainMod .. " + SHIFT + F10", media.volume_down, { repeating = true, locked = true })
hl.bind(mainMod .. " + SHIFT + F11", media.volume_up, { repeating = true, locked = true })

hl.bind(
	mainMod .. " + SHIFT + S",
	hl.dsp.exec_cmd("hyprshot -m region --freeze --raw | satty --filename -"),
	{ locked = true }
)
hl.bind(mainMod .. " + CTRL + S", hl.dsp.exec_cmd("hyprshot -m region --freeze --clipboard-only"), { locked = true })

hl.bind(mainMod .. " + CTRL + H", hl.dsp.focus({ workspace = "-1" }))
hl.bind(mainMod .. " + CTRL + L", hl.dsp.focus({ workspace = "+1" }))

hl.bind(mainMod .. " + CTRL + Left", hl.dsp.focus({ workspace = "-1" }))
hl.bind(mainMod .. " + CTRL + Right", hl.dsp.focus({ workspace = "+1" }))

hl.bind(mainMod .. " + SHIFT + H", hl.dsp.window.move({ direction = "left" }))
hl.bind(mainMod .. " + SHIFT + L", hl.dsp.window.move({ direction = "right" }))

hl.bind(mainMod .. " + SHIFT + Left", hl.dsp.window.move({ direction = "left" }))
hl.bind(mainMod .. " + SHIFT + Right", hl.dsp.window.move({ direction = "right" }))

hl.bind(mainMod .. " + CTRL + SHIFT + H", hl.dsp.window.move({ workspace = "-1" }))
hl.bind(mainMod .. " + CTRL + SHIFT + L", hl.dsp.window.move({ workspace = "+1" }))

hl.bind(mainMod .. " + CTRL + SHIFT + Left", hl.dsp.window.move({ workspace = "-1" }))
hl.bind(mainMod .. " + CTRL + SHIFT + Right", hl.dsp.window.move({ workspace = "+1" }))

hl.bind(mainMod .. " + ALT + H", hl.dsp.window.swap({ direction = "left" }))
hl.bind(mainMod .. " + ALT + L", hl.dsp.window.swap({ direction = "right" }))

hl.bind(mainMod .. " + SHIFT + F", hl.dsp.layout("colresize +conf"))

-- Global Shortcuts
hl.bind("CTRL + SHIFT + M", hl.dsp.pass({ window = "class:^discord$" }))

-- Rules
hl.window_rule({
	name = "suppress-maximize-events",
	match = { class = ".*" },

	suppress_event = "maximize",
})

hl.window_rule({
	name = "fix-xwayland-drags",
	match = {
		class = "^$",
		title = "^$",
		xwayland = true,
		float = true,
		fullscreen = false,
		pin = false,
	},
	no_focus = true,
})

hl.window_rule({
	name = "Steam Friends",
	match = {
		class = "^(steam)$",
		title = "^(Friends List)$",
	},
	float = true,
})

hl.window_rule({
	name = "Steam Settings",
	match = {
		class = "^(steam)$",
		title = "^(Steam Settings)$",
	},
	float = true,
})

hl.window_rule({
	name = "Hyprland Share Picker",
	match = {
		class = "^(hyprland-share-picker)$",
	},
	float = true,
	size = { "(monitor_w*0.72)", "(monitor_h*0.72)" },
})

hl.window_rule({
	name = "Satty",
	match = {
		class = "^(com.gabm.satty)$",
	},
	-- float = true,
	no_anim = true,
	center = true,
})

hl.window_rule({
	name = "File Picker",
	match = {
		class = "^(org.freedesktop.impl.portal.desktop.kde)$",
	},
	float = true,
	size = { "(monitor_w*0.72)", "(monitor_h*0.72)" },
	center = true,
})

hl.window_rule({
	name = "MPV",
	match = {
		class = "^(mpv)$",
	},
	float = true,
	size = { "(monitor_w*0.72)", "(monitor_h*0.72)" },
	center = true,
})

hl.window_rule({
	name = "File manager",
	match = {
		class = "^(org.kde.dolphin)$",
	},
	float = true,
	size = { "(monitor_w*0.72)", "(monitor_h*0.72)" },
	center = true,
})

local overlayLayerRule = hl.layer_rule({
	name = "no-anim-overlay",
	match = { namespace = "^(quickshell|rabarbar)$" },
	no_anim = true,
})
overlayLayerRule:set_enabled(true)

hl.window_rule({
	name = "scrolling_full_width",
	match = { class = "zen|discord|org.ladybird.Ladybird|rox" },

	scrolling_width = 1.0,
})

-- Firefox-based browsers only request the Wayland idle inhibitor for some
-- fullscreen videos, and can drop it for the rest of the session if playback
-- starts while unfocused. Hyprland's idle_inhibit rule feeds the same
-- ext-idle-notify state that quickshell's IdleMonitor respects, so a fullscreen
-- browser keeps the session awake without touching the bar.
hl.window_rule({
	name = "browsers idle inhibit fullscreen",
	match = { class = "^(zen|firefox|org.ladybird.Ladybird)$" },
	idle_inhibit = "fullscreen",
})


hl.window_rule({
	name = "Ladybird sidebar drag",
	match = { class = "^(org.ladybird.Ladybird)$" },
	no_xdg_drags = true,
})

hl.window_rule({
	name = "Games cursor",
	match = { content = "game", fullscreen = true },
	confine_pointer = true,
})

-- local test_timer = hl.timer(function ()
--     hl.notification.create({ text = "Hello", timeout = 1000})
-- end, { timeout = 2000, type = "repeat" })
--
-- hl.bind(mainMod .. " + t", function ()
--     test_timer:set_enabled(not test_timer:is_enabled())
-- end)
-- test_timer:set_enabled(true)
