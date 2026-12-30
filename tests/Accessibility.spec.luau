local Accessibility = require("../packages/framework/src/Accessibility")
local AccessibilityPanel = require("../packages/framework/src/AccessibilityPanel")
local FakeProfileStore = require("./FakeProfileStore")
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local SaveSchema = require("../packages/framework/src/SaveSchema")
local Saves = require("../packages/framework/src/Saves")

local schema = SaveSchema.new({ version = 1, defaults = { settings = Accessibility.defaults() } })

local function player(id)
	return { UserId = id, Parent = "Players", Kick = function() end }
end

-- Fake Instances for the panel's mount test: nodes keep a property bag, children by
-- creation order, a signal per Activated and Roblox-style child access by name.
local function fakeSignal()
	local signal = { fns = {} }
	function signal:Connect(fn)
		table.insert(self.fns, fn)
		return { Disconnect = function() end }
	end
	function signal:Fire(...)
		for _, fn in self.fns do
			fn(...)
		end
	end
	return signal
end

local function fakeMake(className, props, parent)
	local node = { _class = className, _children = {}, Name = className, Activated = fakeSignal() }
	for key, value in props or {} do
		node[key] = value
	end
	function node:FindFirstChildOfClass(class)
		for _, child in self._children do
			if child._class == class then
				return child
			end
		end
		return nil
	end
	node.Parent = parent
	if parent and parent._children then
		table.insert(parent._children, node)
	end
	return setmetatable(node, {
		__index = function(self, key)
			for _, child in self._children do
				if child.Name == key then
					return child
				end
			end
			return nil
		end,
	})
end

local function fakeCas(bound)
	return {
		BindAction = function(_, name, fn)
			bound[name] = fn
		end,
		SetTitle = function() end,
		UnbindAction = function() end,
	}
end

local fakeUi = {
	scale = function(x, y)
		return { sx = x, sy = y }
	end,
	udim = function(x, y)
		return { x = x, y = y }
	end,
	vec = function(x, y)
		return { x = x, y = y }
	end,
	safeInsets = function()
		return "safe"
	end,
	autosizeY = function()
		return "Y"
	end,
	key = function(name)
		return name
	end,
	began = function()
		return "Begin"
	end,
	make = fakeMake,
}

return function(t)
	t.test("settings validate before they are stored", function()
		local data = {}
		t.expect(Accessibility.set(data, "textScale", 1.5) and data.settings.textScale == 1.5)
		t.expect(not Accessibility.set(data, "textScale", 9), "only the offered sizes")
		t.expect(not Accessibility.set(data, "reducedMotion", "yes"), "booleans only")
		t.expect(not Accessibility.set(data, "coins", true), "unknown key")
		t.expect(data.settings.coins == nil and data.settings.textScale == 1.5)
		t.expect(
			Accessibility.set(data, "reducedMotion", true) and Accessibility.get(data).reducedMotion
		)
	end)

	t.test("settings persist across servers through saves", function()
		local saved, sessions = {}, {}
		local store = function()
			return Saves.new({
				profileStore = FakeProfileStore(saved, sessions),
				storeName = "P",
				schema = schema,
			})
		end
		local a, b, alice = store(), store(), player(1)
		local data = a.load(alice)
		t.expect(Accessibility.get(data).textScale == 1, "fresh defaults")
		Accessibility.set(data, "textScale", 1.25)
		Accessibility.set(data, "cameraShake", false)
		a.release(alice)
		local again = Accessibility.get(b.load(alice))
		t.expect(
			again.textScale == 1.25 and again.cameraShake == false and again.reducedMotion == false
		)
	end)

	t.test("older saves get defaults for missing settings", function()
		local settings = Accessibility.get({ settings = { reducedMotion = true } })
		t.expect(settings.reducedMotion and settings.textScale == 1 and settings.cameraShake)
		t.expect(Accessibility.get({}).cameraShake)
		t.expect(Accessibility.get({}).soundEffects, "sound is on by default")
	end)

	t.test("motion, shake and text size follow the settings", function()
		local s = Accessibility.defaults()
		t.expect(Accessibility.shake(s, 0.4) == 0.4 and Accessibility.tween(s, 0.3) == 0.3)
		s.reducedMotion = true
		t.expect(Accessibility.shake(s, 0.4) == 0 and Accessibility.tween(s, 0.3) == 0)
		s.reducedMotion, s.cameraShake = false, false
		t.expect(Accessibility.shake(s, 0.4) == 0, "shake off")
		s.textScale = 1.5
		t.expect(
			Accessibility.textSize(s, 18) == 27
				and Accessibility.textSize(Accessibility.defaults(), 10) == 14
		)
	end)

	t.test("serve: a guarded intent saves the setting and syncs it back", function()
		local events, fired, data = {}, {}, { settings = Accessibility.defaults() }
		local alice = player(1)
		local saves = {
			get = function(p)
				return if p == alice then data else nil
			end,
		}
		local server = Accessibility.serve(saves, function(name)
			local e = {
				FireClient = function(_, p, settings)
					table.insert(fired, { player = p, settings = settings })
				end,
				OnServerEvent = {
					Connect = function(self, fn)
						self.fn = fn
					end,
				},
			}
			events[name] = e
			return e
		end)
		local set = events.SetAccessibility.OnServerEvent.fn
		set(alice, "textScale", 1.25)
		t.expect(
			data.settings.textScale == 1.25 and #fired == 1 and fired[1].settings.textScale == 1.25
		)
		set(alice, "textScale", "huge")
		set(alice, "coins", 5)
		set(alice, "reducedMotion", 1)
		t.expect(#fired == 1 and data.settings.coins == nil, "bad calls change nothing")
		set(player(2), "cameraShake", false)
		t.expect(#fired == 1, "no save loaded, nothing stored")
		server.push(alice)
		t.expect(#fired == 2 and fired[2].player == alice)
		set(alice, "effects", "lite")
		t.expect(data.settings.effects == "lite" and fired[3].settings.effects == "lite")
		set(alice, "effects", "ultra")
		set(alice, "effects", true)
		set(alice, "effects", string.rep("lite", 50))
		set(alice, "reducedMotion", "full")
		t.expect(#fired == 3 and data.settings.effects == "lite", "only known effects levels")
	end)

	t.test("critters: Show by default and for older saves, only known views", function()
		t.expect(Accessibility.defaults().critters == "show")
		t.expect(Accessibility.get({ settings = { reducedMotion = true } }).critters == "show")
		local data = { settings = Accessibility.defaults() }
		t.expect(Accessibility.set(data, "critters", "hide") and data.settings.critters == "hide")
		t.expect(
			not Accessibility.set(data, "critters", "gone") and data.settings.critters == "hide"
		)
		t.expect(not Accessibility.set(data, "critters", true), "a view, not a boolean")
	end)

	t.test("effects: auto by default, kept by older saves, refused unless known (#1146)", function()
		t.expect(Accessibility.defaults().effects == "auto")
		t.expect(Accessibility.get({ settings = { reducedMotion = true } }).effects == "auto")
		local data = { settings = Accessibility.defaults() }
		t.expect(Accessibility.set(data, "effects", "full") and data.settings.effects == "full")
		t.expect(not Accessibility.set(data, "effects", "max") and data.settings.effects == "full")
		t.expect(not Accessibility.set(data, "textScale", "lite"), "strings only for effects")
	end)

	t.test("volumes: defaults, older saves, whole 0-100 only (#1567)", function()
		local d = Accessibility.defaults()
		t.expect(d.music == 80 and d.sfx == 100, "defaults keep today's mix")
		t.expect(
			Accessibility.get({ settings = { music = 40 } }).sfx == 100,
			"older saves fall back"
		)
		local data = { settings = Accessibility.defaults() }
		t.expect(
			Accessibility.set(data, "music", 65) and data.settings.music == 65,
			"volume stores"
		)
		t.expect(not Accessibility.set(data, "sfx", 150), "over 100 refused")
		t.expect(not Accessibility.set(data, "sfx", -5), "under 0 refused")
		t.expect(not Accessibility.set(data, "music", 12.5), "fractions refused")
		t.expect(not Accessibility.set(data, "music", "loud"), "strings refused")
		t.expect(data.settings.music == 65 and data.settings.sfx == 100, "refusals change nothing")
	end)

	t.test(
		"rarity cues: off by default, booleans only, a row only for a host that draws them (#1196)",
		function()
			t.expect(Accessibility.defaults().rarityCues == false)
			t.expect(Accessibility.get({ settings = { effects = "lite" } }).rarityCues == false)
			local data = { settings = Accessibility.defaults() }
			t.expect(
				Accessibility.set(data, "rarityCues", true) and data.settings.rarityCues == true
			)
			t.expect(not Accessibility.set(data, "rarityCues", "on") and data.settings.rarityCues)
			local settings = Accessibility.defaults()
			t.expect(#AccessibilityPanel.rows(settings, AccessibilityPanel.STRINGS) == 6)
			local rows = AccessibilityPanel.rows(settings, AccessibilityPanel.STRINGS, true)
			t.expect(#rows == 7 and rows[7].key == "rarityCues" and rows[7].next == true)
			t.expect(rows[7].text == "Colour-blind cues: Off")
			t.expect(rows[6].key == "invertY" and rows[6].text == "Invert up/down: Off")
		end
	)

	t.test("rows skip the keys a host draws as its own controls (#1756)", function()
		local skip = { soundEffects = true, reducedMotion = true, invertY = true }
		local rows = AccessibilityPanel.rows(
			Accessibility.defaults(),
			AccessibilityPanel.STRINGS,
			true,
			skip
		)
		t.expect(#rows == 4 and rows[4].key == "rarityCues", "toggles moved to the card")
		local keys = {}
		for _, row in rows do
			keys[row.key] = true
		end
		t.expect(not keys.soundEffects and not keys.invertY and keys.goalHints, "keeps the rest")
	end)

	t.test(
		"kite views: show by default, only their own modes, never another key's (#1170)",
		function()
			local d = Accessibility.defaults()
			t.expect(d.otherKites == "show" and d.myKite == "show")
			t.expect(Accessibility.get({ settings = { effects = "lite" } }).otherKites == "show")
			local data = { settings = Accessibility.defaults() }
			t.expect(
				Accessibility.set(data, "otherKites", "hide") and data.settings.otherKites == "hide"
			)
			t.expect(Accessibility.set(data, "myKite", "faded") and data.settings.myKite == "faded")
			-- Persia, 12-27: your own kite may hide now (still equipped); an unknown value still fails.
			t.expect(Accessibility.set(data, "myKite", "hide") and data.settings.myKite == "hide")
			t.expect(not Accessibility.set(data, "myKite", "gone"), "only the listed modes")
			Accessibility.set(data, "myKite", "faded")
			t.expect(not Accessibility.set(data, "otherKites", true))
			t.expect(not Accessibility.set(data, "effects", "hide"), "no kite mode for effects")
			t.expect(data.settings.otherKites == "hide" and data.settings.myKite == "faded")
			t.expect(#AccessibilityPanel.rows(d, AccessibilityPanel.STRINGS) == 6, "no panel rows")
		end
	)

	t.test("serve: onSet hears each accepted change only (#1196)", function()
		local events, heard, data = {}, {}, { settings = Accessibility.defaults() }
		local alice = player(1)
		Accessibility.serve({
			get = function()
				return data
			end,
		}, function(name)
			local e = {
				FireClient = function() end,
				OnServerEvent = {
					Connect = function(self, fn)
						self.fn = fn
					end,
				},
			}
			events[name] = e
			return e
		end, function(p, key, value)
			table.insert(heard, { p = p, key = key, value = value })
		end)
		events.SetAccessibility.OnServerEvent.fn(alice, "rarityCues", true)
		events.SetAccessibility.OnServerEvent.fn(alice, "rarityCues", 3)
		t.expect(#heard == 1 and heard[1].p == alice and heard[1].key == "rarityCues")
		t.expect(heard[1].value == true)
	end)

	t.test("panel rows describe the next value a tap sends (#339)", function()
		local rows = AccessibilityPanel.rows(
			{ textScale = 1.5, reducedMotion = true, cameraShake = false, soundEffects = true },
			AccessibilityPanel.STRINGS
		)
		t.expect(#rows == 6 and rows[1].text == "Text size: 150%") -- + Goal hints + invertY
		t.expect(rows[4].text == "Sound effects: On" and rows[4].next == false)
		t.expect(rows[1].next == 1 and rows[2].next == false and rows[3].next == true)
		t.expect(rows[2].text == "Reduced motion: On" and rows[3].text == "Camera shake: Off")
	end)

	t.test("panel mounts on fake Instances and drives intents (#339)", function()
		local gui = fakeMake("ScreenGui", {})
		local intents, sync, bound = {}, fakeSignal(), {}
		local remotes = {
			SetAccessibility = {
				FireServer = function(_, key, value)
					table.insert(intents, { key = key, value = value })
				end,
			},
			AccessibilitySync = { OnClientEvent = sync },
		}
		local savedUi = AccessibilityPanel.ui
		AccessibilityPanel.ui = fakeUi
		local mounted = AccessibilityPanel.mount(remotes, nil, {
			gui = gui,
			cas = fakeCas(bound),
			minText = 14,
		})
		AccessibilityPanel.ui = savedUi

		t.expect(gui.ScreenInsets == "safe" and mounted.root.Parent == gui)
		local gearMin = mounted.gear:FindFirstChildOfClass("UISizeConstraint").MinSize
		t.expect(gearMin.x == 44 and gearMin.y == 44, "touch floor on the gear")
		t.expect(
			#mounted.buttons == 6 and mounted.buttons[1].Text == "Text size: 100%",
			"rows shown from defaults before the first sync"
		)

		t.expect(mounted.root.Visible == false, "starts closed")
		mounted.gear.Activated:Fire()
		t.expect(mounted.root.Visible == true, "gear opens")
		bound.AccessibilityMenu("AccessibilityMenu", "Begin")
		t.expect(mounted.root.Visible == false, "action toggles")
		bound.AccessibilityMenu("AccessibilityMenu", "End")
		t.expect(mounted.root.Visible == false, "the release leaves it as the press did")

		mounted.buttons[2].Activated:Fire()
		t.expect(
			intents[1].key == "reducedMotion" and intents[1].value == true,
			"toggle sends the next value"
		)
		mounted.buttons[1].Activated:Fire()
		t.expect(intents[2].key == "textScale" and intents[2].value == 1.25)
		mounted.sync({ textScale = 1, reducedMotion = true, cameraShake = true })
		t.expect(mounted.buttons[2].Text == "Reduced motion: On", "a host's sync shows (#1146)")

		sync:Fire({ textScale = 1.5, reducedMotion = true, cameraShake = true })
		t.expect(mounted.buttons[1].Text == "Text size: 150%")
		t.expect(mounted.buttons[1].UITextSizeConstraint.MinTextSize == 21)

		local label = fakeMake("TextLabel", {})
		mounted.applyText(label)
		t.expect(label:FindFirstChildOfClass("UITextSizeConstraint").MinTextSize == 21)
		sync:Fire(Accessibility.defaults())
		t.expect(label.UITextSizeConstraint.MinTextSize == 14, "applyText follows syncs")
	end)

	-- Every playable template wires the settings (#340 + #342); a new template's client and
	-- server are checked automatically. `DEFAULTS` names the shared module whose `defaults`
	-- feed the save schema.
	local DEFAULTS: { [string]: string } = { defense = "Meta" }

	for _, template in fs.readDir("templates") do
		if
			not (
				fs.isFile(`templates/{template}/src/client/init.client.luau`)
				and fs.isFile(`templates/{template}/src/server/init.server.luau`)
			)
		then
			continue
		end
		t.test(`{template} serves the settings and saves their defaults`, function()
			local server = fs.readFile(`templates/{template}/src/server/init.server.luau`)
			t.expect(
				string.find(server, "Accessibility.serve(", 1, true) ~= nil,
				`{template} server never calls Accessibility.serve`
			)
			t.expect(
				string.find(server, "defaults.settings = Accessibility.defaults()", 1, true) ~= nil,
				`{template} save defaults lack settings`
			)
		end)
		t.test(`{template} mounts the settings panel`, function()
			local client = fs.readFile(`templates/{template}/src/client/init.client.luau`)
			t.expect(
				string.find(client, "AccessibilityPanel.mount(", 1, true) ~= nil,
				`{template} client never mounts AccessibilityPanel`
			)
		end)
		t.test(`{template}: a v1 save gains the settings defaults`, function()
			local config = require(`../templates/{template}/src/shared/Config`)
			local rules =
				require(`../templates/{template}/src/shared/{DEFAULTS[template] or "Rules"}`)
			local defaults = rules.defaults(config)
			defaults.settings = Accessibility.defaults()
			local save = SaveSchema.new({
				version = config.saveVersion,
				defaults = defaults,
				migrations = rules.migrations,
			})
			local old = serde.decode("json", fs.readFile(`tests/fixtures/saves/{template}/v1.json`))
			local data = save:load(old)
			t.expect(data and Accessibility.get(data).textScale == 1, "v1 save lost settings")
		end)
	end

	t.test("a menu-hosted panel draws no gear and opens through toggle (#722)", function()
		local gui = fakeMake("ScreenGui", {})
		local remotes = {
			SetAccessibility = { FireServer = function() end },
			AccessibilitySync = { OnClientEvent = fakeSignal() },
		}
		local savedUi = AccessibilityPanel.ui
		AccessibilityPanel.ui = fakeUi
		local mounted = AccessibilityPanel.mount(remotes, nil, { gui = gui, menu = true })
		AccessibilityPanel.ui = savedUi
		t.expect(mounted.gear == nil and mounted.root.Visible == false, "no gear, closed")
		mounted.toggle()
		t.expect(mounted.root.Visible == true, "the menu opens it")
	end)
end
