-- MapPins (#1200): zone pads published for the minimap, and MiniMapShown logged once a session
-- per player with its look, never for a look the schema does not know.
local roblox = require("@lune/roblox")
local MapPins = require("../templates/simulator/src/server/MapPins")

return function(t)
	t.test("each zone pad is a MapZone_<id> attribute: x, half width, z", function()
		local into = roblox.Instance.new("Folder")
		local pad = roblox.Instance.new("Part")
		pad.Size, pad.CFrame = roblox.Vector3.new(80, 2, 80), roblox.CFrame.new(250, 29, -10)
		MapPins.publish({ meadow = pad }, into, roblox.Vector3)
		local got = into:GetAttribute("MapZone_meadow")
		t.expect(got == roblox.Vector3.new(250, 40, -10), tostring(got))
	end)

	t.test("MiniMapShown logs once per player and session, valued at the look", function()
		local events = {}
		local pins = MapPins.new({
			custom = function(_, name: string, value: number)
				table.insert(events, `{name}={value}`)
			end,
		})
		t.expect(pins.shown("a", {}, "strip"), "the first show logs")
		t.expect(not pins.shown("a", {}, "card"), "a second show this session does not")
		t.expect(pins.shown("b", {}, "card") and not pins.shown("c", {}, "radar"), "unknown look")
		pins.leave("a")
		t.expect(pins.shown("a", {}, "card"), "a new session logs again")
		local got = table.concat(events, ",")
		t.expect(got == "MiniMapShown=2,MiniMapShown=1,MiniMapShown=1", got)
	end)
end
