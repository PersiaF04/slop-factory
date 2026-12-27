-- ZoneHud (#1214): added HUD elements take the zone's tokens at once, cross-fade on Motion's
-- "grade" timing when the server moves the player to another zone, and are dropped when
-- destroyed; text keeps reading on skyDeep.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Theme = require("../templates/simulator/src/shared/Theme")
local ZoneHud = require("../templates/simulator/src/client/ui/ZoneHud")
local ZoneTheme = require("../templates/simulator/src/shared/ZoneTheme")

local function signal()
	local s = { fns = {} }
	function s.Connect(_, fn)
		table.insert(s.fns, fn)
		return {
			Disconnect = function()
				table.remove(s.fns, table.find(s.fns, fn))
			end,
		}
	end
	s.Once = s.Connect
	function s.Fire()
		for _, fn in table.clone(s.fns) do
			fn()
		end
	end
	return s
end

local function rig(config: any, zone: string?)
	local s = { attrs = { Zone = zone }, changed = signal(), tweens = {} }
	s.player = {
		GetAttribute = function(_, name)
			return s.attrs[name]
		end,
		GetAttributeChangedSignal = function(_, name)
			assert(name == "Zone", name)
			return s.changed
		end,
	}
	s.hud = ZoneHud.mount({
		player = s.player,
		config = config,
		zoneTheme = ZoneTheme,
		theme = Theme,
		motion = {
			tween = function(instance, name, goal)
				table.insert(s.tweens, { instance = instance, name = name, goal = goal })
			end,
		},
		Color3 = {
			fromHex = function(hex)
				return hex
			end,
		},
	})
	function s.go(id: string?)
		s.attrs.Zone = id
		s.changed.Fire()
	end
	return s
end

local function element()
	return { Destroying = signal() }
end

return function(t)
	local config = luau.load(fs.readFile("games/kite-rush/Config.luau"))()

	t.test("an added element takes the current zone's token at once", function()
		local s, bar, text = rig(config, "cliffs"), element(), element()
		s.hud.add(bar, "BackgroundColor3", "skyDeep")
		s.hud.add(text, "TextColor3", "text")
		local k = ZoneTheme.tokens(config, "cliffs")
		t.expect(bar.BackgroundColor3 == k.skyDeep, "skyDeep of the cliffs")
		t.expect(text.TextColor3 == k.chalk, "chalk reads on skyDeep")
		t.expect(#s.tweens == 0, "nothing fades on add")
	end)

	t.test("a zone change cross-fades every element on the grade timing", function()
		local s, bar, fill = rig(config, nil), element(), element()
		s.hud.add(bar, "BackgroundColor3", "skyDeep")
		s.hud.add(fill, "BackgroundColor3", "sky")
		s.go("peak")
		local k = ZoneTheme.tokens(config, "peak")
		t.expect(#s.tweens == 2, `{#s.tweens} tweens`)
		for _, tw in s.tweens do
			t.expect(tw.name == "grade", "the sky grade's timing")
			local want = if tw.instance == bar then k.skyDeep else k.sky
			t.expect(tw.goal.BackgroundColor3 == want, "to the storm's token")
		end
		s.go("peak")
		t.expect(#s.tweens == 2, "the same zone again does not fade")
	end)

	t.test("a destroyed element drops out, and destroy disconnects", function()
		local s, bar = rig(config, "meadow"), element()
		s.hud.add(bar, "BackgroundColor3", "skyDeep")
		bar.Destroying.Fire()
		s.go("moon")
		t.expect(#s.tweens == 0, "no tween on a destroyed element")
		local other = element()
		s.hud.add(other, "BackgroundColor3", "sky")
		s.hud.destroy()
		t.expect(#s.changed.fns == 0, "the Zone listener is gone")
	end)
end
