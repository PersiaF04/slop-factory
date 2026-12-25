local fs = require("@lune/fs")
local AccessibilityMenu = require("../packages/framework/src/AccessibilityMenu")
local Accessibility = require("../packages/framework/src/Accessibility")
local FakeProfileStore = require("./FakeProfileStore")
local SaveSchema = require("../packages/framework/src/SaveSchema")
local Saves = require("../packages/framework/src/Saves")

local schema = SaveSchema.new({ version = 1, defaults = { settings = Accessibility.defaults() } })

local function player(id)
	return { UserId = id, Parent = "Players", Kick = function() end }
end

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
	end)

	t.test("menu rows cycle the text size and flip the toggles", function()
		local rows = AccessibilityMenu.rows(Accessibility.defaults())
		t.expect(#rows == 3 and rows[1].text == "Text size: 100%" and rows[1].next == 1.25)
		t.expect(rows[2].text == "Reduced motion: Off" and rows[2].next == true)
		t.expect(rows[3].text == "Camera shake: On" and rows[3].next == false)
		local big = { textScale = 1.5, reducedMotion = true, cameraShake = true }
		t.expect(AccessibilityMenu.rows(big)[1].next == 1, "wraps back to 100%")
		for _, row in rows do
			t.expect(
				Accessibility.set({}, row.key, row.next),
				"every tap is accepted by the server"
			)
		end
	end)

	t.test("serve: RequestAccessibility replies with the saved settings", function()
		local events, fired = {}, {}
		local alice = player(1)
		local saves = {
			get = function()
				return { settings = { textScale = 1.5, reducedMotion = true, cameraShake = false } }
			end,
		}
		Accessibility.serve(saves, function(name)
			events[name] = {
				FireClient = function(_, p, settings)
					table.insert(fired, settings)
				end,
				OnServerEvent = {
					Connect = function(self, fn)
						self.fn = fn
					end,
				},
			}
			return events[name]
		end)
		events.RequestAccessibility.OnServerEvent.fn(alice)
		t.expect(#fired == 1 and fired[1].textScale == 1.5 and fired[1].reducedMotion)
	end)

	t.test("the simulator wires the menu, the intent and the save defaults", function()
		local server = fs.readFile("templates/simulator/src/server/init.server.luau")
		for _, call in { "Accessibility.serve(", "Accessibility.defaults()", "accessibility.push(" } do
			t.expect(string.find(server, call, 1, true), `simulator server lacks {call}`)
		end
		local client = fs.readFile("templates/simulator/src/client/init.client.luau")
		t.expect(
			string.find(client, "AccessibilityMenu.mount(", 1, true),
			"simulator client lacks the menu"
		)
	end)
end
