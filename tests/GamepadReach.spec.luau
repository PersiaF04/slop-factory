-- Gamepad reachability (#1756): every interactive element a menu panel or overlay card owns
-- is reachable by a gamepad. GuiButton is Selectable by default, so a button is unreachable
-- only when code sets Selectable = false — each of those is a deliberate input sink and must
-- say so (the gamepad-select device rule). Cards in `roots` are adopted by ui/PadNav: a
-- SelectionGroup the selection cannot leave, SelectedObject landing on the first button when
-- the card opens, B bound to close. Cards that open outside `roots` reach the pad through a
-- `focus` dep (ui/PadFocus) which sets SelectedObject at the open seam. Between buttons the
-- engine's default directional navigation walks the card, so no NextSelection wiring is
-- needed; a NextSelection override is still allowed, never required.
local fs = require("@lune/fs")

local CLIENT = "templates/simulator/src/client"

-- Non-comment code lines of a client file.
local function code(path: string): { string }
	local out = {}
	for line in string.gmatch(fs.readFile(path) .. "\n", "([^\n]*)\n") do
		table.insert(out, (string.gsub(line, "%-%-.*$", "")))
	end
	return out
end

local function walk(dir: string, out: { string }?): { string }
	out = out or {}
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			walk(path, out)
		elseif string.find(name, "%.luau$") then
			table.insert(out, path)
		end
	end
	return out
end

return function(t)
	t.test("only the four input sinks opt out of the pad selection", function()
		local sinks = {
			["DuneCards.luau"] = 1, -- the dim behind a card: a tap closes, the pad lands inside
			["FriendsChip.luau"] = 1, -- the chip is unselectable until the invite check lands
			["PanelFx.luau"] = 1, -- the scrim sinks taps; it never takes the selection
			["ToastCard.luau"] = 1, -- selection stays on the menus; toasts time out
		}
		for _, path in walk(CLIENT) do
			local file, found = string.match(path, "([^/]+)$"), 0
			for _, line in code(path) do
				if string.find(line, "Selectable%s*=%s*false") then
					found += 1
				end
			end
			t.expect(
				found <= (sinks[file :: string] or 0),
				`{file}: {found} Selectable=false sites; an interactive element must stay Selectable`
			)
			sinks[file :: string] = nil -- seen; a drop below the baseline fails the next expect
		end
		for file in sinks do
			t.expect(false, `{file} no longer opts out — remove it from the sink baseline`)
		end
	end)

	t.test("every Panels-layer card with buttons joins roots or takes a focus seam", function()
		for _, path in walk(CLIENT) do
			local lines = code(path)
			local panels, buttons = false, false
			for _, line in lines do
				panels = panels or string.find(line, 'layers%.get%(%s*"Panels"') ~= nil
				buttons = buttons
					or string.find(line, '"TextButton"') ~= nil
					or string.find(line, '"ImageButton"') ~= nil
			end
			if panels and buttons then
				local joined = table.concat(lines, "\n")
				t.expect(
					string.find(joined, "roots") or string.find(joined, "focus"),
					`{string.match(path, "([^/]+)$")} opens a Panels-layer card with no gamepad seam: register it in roots (ui/PadNav) or hand the card a focus dep`
				)
			end
		end
	end)

	t.test("menu cards are adopted: SelectedObject on open, group-bound, B closes", function()
		local nav = fs.readFile(`{CLIENT}/ui/PadNav.luau`)
		for _, needle in
			{
				"SelectionGroup",
				"GuiService.SelectedObject",
				'o:IsA("GuiButton") and o.Selectable',
				"Actions.bind",
			}
		do
			t.expect(string.find(nav, needle, 1, true) ~= nil, `ui/PadNav.luau: {needle}`)
		end
		local init = fs.readFile(`{CLIENT}/init.client.luau`)
		t.expect(
			string.find(init, "require(script.ui.PadNav).mount(env, roots, remotes)", 1, true)
				~= nil,
			"PadNav mounts over roots"
		)
		-- the join moved into client/WelcomeView with the welcome mount (the #1756 split)
		local welcome = fs.readFile(`{CLIENT}/WelcomeView.luau`)
		t.expect(
			string.find(welcome, "env.roots.welcome, card.root.Parent", 1, true) ~= nil,
			"the welcome-back card joins roots so the pad lands on Claim"
		)
	end)

	t.test("the focus seam lands on a button only while a gamepad leads", function()
		local seam = fs.readFile(`{CLIENT}/ui/PadFocus.luau`)
		for _, needle in
			{ "GuiService.SelectedObject = button", "Device.read().gamepad", "device.Device" }
		do
			t.expect(string.find(seam, needle, 1, true) ~= nil, `ui/PadFocus.luau: {needle}`)
		end
		t.expect(
			not string.find(seam, "UserInputService", 1, true),
			"the device read comes from the framework, never a UserInputService sniff"
		)
		local card = fs.readFile(`{CLIENT}/ui/ResultCard.luau`)
		t.expect(
			string.find(card, "d.focus(again)", 1, true) ~= nil,
			"the result card selects Again when it opens"
		)
		for _, path in
			{
				"ui/MinigameResult.luau",
				"ui/DiveTutor.luau",
				"ObbyTutor.luau",
				"RingsTutor.luau",
				"RaidTutor.luau",
			}
		do
			t.expect(
				string.find(fs.readFile(`{CLIENT}/{path}`), "focus") ~= nil,
				`{path} mounts a ResultCard without a focus seam`
			)
		end
	end)
end
