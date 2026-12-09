local _M = {}
function _M.getHostname()
	local f = io.popen("/bin/hostname")
	if f then
		local hostname = f:read("*a") or ""
		f:close()
		hostname = string.gsub(hostname, "\n$", "")
		return hostname
	end
end

function _M.randomiseWallpaper(time)
	hl.timer(function()
		hl.exec_cmd([[sh -c 'img=$(find ~/.wallpapers -type f \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.gif" -o -iname "*.webp" \) | shuf -n 1); [ -n "$img" ] && awww img "$img" --transition-type random']])
	end, { timeout = time, type = "repeat" })
end

function _M.toggleDolphin()
	local wins = hl.get_windows({ class = "org.kde.dolphin" })
	local active = hl.get_active_window()

	if #wins == 0 then
		hl.exec_cmd("dolphin", {float = false})
		return
	end

	local win = wins[1]

	if active ~= nil and active.address == win.address then
		hl.dispatch(hl.dsp.window.move({
			window = win,
			workspace = "special:shadowrealm",
			follow = false,
		}))
        return
	end

	local ws = hl.get_active_workspace()

	if ws ~= nil then
		hl.dispatch(hl.dsp.window.move({
			window = win,
			workspace = ws,
			follow = false,
		}))
	end

	hl.dispatch(hl.dsp.focus({ window = win }))
end

-- Toggle the external display between mirroring eDP-1 and extending.
-- Flips the fallback monitor rule (output = "") at runtime: hl.monitor()
-- replaces the rule by name and schedules REFRESH_MONITOR_STATES, so the
-- change applies immediately without a config reload.
function _M.toggleMirror()
	local external
	for _, mon in ipairs(hl.get_monitors()) do
		if mon.name ~= "eDP-1" then
			external = mon
			break
		end
	end

	if not external then
		hl.notification.create({ text = "No external display connected", timeout = 2000 })
		return
	end

	if external.is_mirror then
		hl.monitor({ output = "", mirror = "" })
	else
		hl.monitor({ output = "", mirror = "eDP-1" })
	end

	-- let socket2 listeners know the layout changed
	hl.dispatch(hl.dsp.event("displaymirror_toggled"))
end
return _M
