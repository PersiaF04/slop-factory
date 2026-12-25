-- The #746 HUD gate: every template declares its HUD in src/shared/Slots.luau, laid out
-- by device/Fit on every screen (text-bearing slots measured via `text`, overlaps only
-- inside a shared `group`, 44 pt taps), and no menu panel opens on join. Templates not
-- there yet sit on Score.HUD_ALLOW with their lane's issue; the list may only shrink.
local fs = require("@lune/fs")
local JoinOpen = require("./device/JoinOpen")
local Score = require("../tools/scorecard/score")

return function(t)
	t.test(
		"every template clears the gate or sits on the allow-list, which only shrinks",
		function()
			for _, name in fs.readDir("templates") do
				local findings, allow = Score.hudFindings(name), Score.HUD_ALLOW[name]
				if allow then
					t.expect(#findings > 0, `{name} passes: remove it from HUD_ALLOW ({allow})`)
				else
					t.expect(#findings == 0, `{name}: {#findings} findings, first {findings[1]}`)
				end
			end
		end
	)

	t.test("the scorecard's devices item runs the same gate", function()
		local devices
		for _, item in Score.ITEMS do
			devices = if item.key == "devices" then item else devices
		end
		t.expect(devices, "no devices item on the scorecard")
		for _, name in fs.readDir("templates") do
			local slots = `templates/{name}/src/shared/Slots.luau`
			local pass = #Score.hudFindings(name) == 0
			local r = devices.check(name)
			local want = pass or (Score.HUD_ALLOW[name] and fs.isFile(slots))
			t.expect(r.ok == (want == true), `{name}: {r.note}`)
		end
	end)

	t.test("a StreakPanel mount needs menu = true or a MouseButton1Down badge watch", function()
		local bare = "StreakPanel.mount(remotes, nil, { gui = gui })"
		t.expect(#JoinOpen.check(bare) == 1, "a bare mount opens the panel on join")
		local menu = "StreakPanel.mount(remotes, nil, { gui = gui, menu = true })"
		t.expect(#JoinOpen.check(menu) == 0, "menu = true opens from the button only")
		local badge = `{bare}\nstreak.open.MouseButton1Down:Connect(function() end)`
		t.expect(#JoinOpen.check(badge) == 0, "the badge watch marks the player's own open")
		t.expect(#JoinOpen.check("-- no panels") == 0, "a client without the panel is clean")
	end)
end
