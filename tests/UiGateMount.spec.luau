-- GateMount (#1193): real gates (GateWorld) dressed by pooled GateCard sets as they stream in
-- and out, and a prompt that fires only the server-checked intents.
local roblox = require("@lune/roblox")
local Config = require("../games/kite-rush/Config")
local GateMount = require("../templates/simulator/src/client/ui/GateMount")
local GateWorld = require("../templates/simulator/src/server/GateWorld")
local Theme = require("../templates/simulator/src/shared/Theme")
local ZoneGates = require("../templates/simulator/src/shared/ZoneGates")
local ZoneTheme = require("../templates/simulator/src/shared/ZoneTheme")
local FakeUi = require("./FakeUi")

local function const(value: any)
	return function()
		return value
	end
end

local function rig(balance: number)
	local spots = { { zone = "cliffs", x = 100, z = 0, angle = 0 } }
	table.insert(spots, { zone = "peak", x = 0, z = 100, angle = math.pi / 2 })
	local root = GateWorld.build(
		roblox,
		Theme,
		roblox.Instance.new("Model"),
		spots,
		50,
		const(Theme.zoneHue.cliff)
	)
	local w = { root = root, attrs = {}, fired = {}, on = {} }
	w.added, w.removed = FakeUi.signal(), FakeUi.signal()
	local tags = { GetInstanceAddedSignal = const(w.added), GetTagged = const(root:GetChildren()) }
	tags.GetInstanceRemovedSignal = const(w.removed)
	w.api = GateMount.mount({ rbx = roblox }, {
		rules = ZoneGates,
		hues = ZoneTheme,
		theme = Theme,
		config = Config,
		player = {
			GetAttribute = function(_, k)
				return w.attrs[k]
			end,
		},
		remotes = {
			FindFirstChild = function(_, name)
				return {
					FireServer = function()
						table.insert(w.fired, name)
					end,
				}
			end,
		},
		gui = roblox.Instance.new("Folder"),
		collection = tags,
		phone = true,
		abbreviate = tostring,
		have = const(balance),
		on = function(node, event, fn) -- Lune instances have no events
			table.insert(w.on, { node = node, event = event, fn = fn })
		end,
	})
	return w
end

return function(t)
	t.test("streamed-in gates get a card and prompt; streamed-out sets are reused", function()
		local w = rig(0)
		local cliffs = w.root.cliffs
		local prompt = cliffs.Veil:FindFirstChildWhichIsA("ProximityPrompt")
		local reach = cliffs.Veil.CFrame.Position - cliffs.Step.CFrame.Position -- from the step
		t.expect(reach.Magnitude + 3 < prompt.MaxActivationDistance and w.api.live() == 2, "reach")
		t.expect(not prompt.Enabled, "short of Breeze: no prompt to press")
		w.removed:Fire(cliffs)
		t.expect(w.api.live() == 1 and prompt.Parent == nil, "streamed out: the set is pooled")
		w.added:Fire(cliffs)
		t.expect(w.api.live() == 2 and prompt.Parent == cliffs.Veil, "the set is reused")
		t.expect(#w.on == 2, "no new set was built")
	end)

	t.test("a ready gate buys then flies, and an open gate's prompt travels", function()
		local w = rig(1e9)
		local prompt = w.root.cliffs.Veil:FindFirstChildWhichIsA("ProximityPrompt")
		t.expect(prompt.Enabled and prompt.HoldDuration > 0, "a buy is a deliberate hold")
		for _, h in w.on do
			if h.node == prompt then
				h.fn()
			end
		end
		t.expect(table.concat(w.fired, ",") == "UnlockZone,EnterZone,GateUsed", "intents only")
		w.attrs.Zone_cliffs = true
		w.api.refresh()
		t.expect(prompt.Enabled and prompt.HoldDuration == 0, "open: travel is a tap")
	end)
end
