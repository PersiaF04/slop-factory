-- GateMount (#1193): real gates (GateWorld) dressed by pooled GateCard sets as they stream in
-- and out, a prompt that fires only the server-checked intents, a burst when a gate opens
-- (never on join) and a veil that flies once per rest.
local roblox = require("@lune/roblox")
local Config = require("../games/kite-rush/Config")
local GateMount = require("../templates/simulator/src/client/ui/GateMount")
local GateWorld = require("../templates/simulator/src/server/GateWorld")
local Theme = require("../templates/simulator/src/shared/Theme")
local ZoneGates = require("../templates/simulator/src/shared/ZoneGates")
local ZoneTheme = require("../templates/simulator/src/shared/ZoneTheme")
local FakeUi = require("./FakeUi")

local function nop() end
local function const(value: any)
	return function()
		return value
	end
end

local function rig(balance: number)
	local spots = { { zone = "cliffs", x = 100, z = 0, angle = 0 } }
	table.insert(spots, { zone = "peak", x = 0, z = 100, angle = math.pi / 2 })
	local root = GateWorld.build(roblox, Theme, roblox.Instance.new("Model"), spots, 50, function()
		return Theme.zoneHue.cliff
	end)
	local w = { root = root, attrs = {}, fired = {}, on = {}, bursts = {}, clock = 0 }
	w.body = roblox.Instance.new("Model")
	w.added, w.removed = FakeUi.signal(), FakeUi.signal()
	local tags = { GetInstanceAddedSignal = const(w.added), GetTagged = const(root:GetChildren()) }
	tags.GetInstanceRemovedSignal = const(w.removed)
	local fx = { pop = nop }
	function fx.particles(emitter, n)
		table.insert(w.bursts, { emitter, n })
	end
	w.api = GateMount.mount({ rbx = roblox, fx = fx, motion = { scale = nop } }, {
		rules = ZoneGates,
		hues = ZoneTheme,
		theme = Theme,
		config = Config,
		now = function()
			return w.clock
		end,
		player = {
			Character = w.body,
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
			local h = { node = node, event = event, fn = fn }
			table.insert(w.on, h)
			return {
				Disconnect = function()
					h.fn = nil
				end,
			}
		end,
	})
	function w.handler(node, event) -- Lune makes a new key per access: compare with ==
		for _, h in w.on do
			if h.node == node and h.event == event then
				return h.fn
			end
		end
		return nil
	end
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
		local prompts = 0
		for _, h in w.on do
			prompts += if h.event == "Triggered" then 1 else 0
		end
		t.expect(prompts == 2, "no new set was built")
	end)

	t.test("a ready gate buys then flies, and an open gate's prompt travels", function()
		local w = rig(1e9)
		local prompt = w.root.cliffs.Veil:FindFirstChildWhichIsA("ProximityPrompt")
		t.expect(prompt.Enabled and prompt.HoldDuration > 0, "a buy is a deliberate hold")
		w.handler(prompt, "Triggered")()
		t.expect(table.concat(w.fired, ",") == "UnlockZone,EnterZone,GateUsed", "intents only")
		w.attrs.Zone_cliffs = true
		w.api.refresh()
		t.expect(prompt.Enabled and prompt.HoldDuration == 0, "open: travel is a tap")
	end)

	t.test("a gate that opens bursts once, in budget, never for zones owned on join", function()
		local w = rig(0)
		for _, zone in Config.zones do
			w.attrs[`Zone_{zone.id}`] = zone.id == "peak" -- owned before the first full view
		end
		w.api.refresh()
		t.expect(#w.bursts == 0, "quiet on join")
		w.attrs.Zone_cliffs = true
		w.api.refresh()
		w.api.refresh()
		t.expect(#w.bursts == 1 and w.bursts[1][1].Parent == w.root.cliffs.Keystone, "one burst")
		t.expect(w.bursts[1][2] <= 8, "inside FxPool's budget")
	end)

	t.test("walking through an open gate's veil flies once per rest", function()
		local w = rig(0)
		local veil, foot = w.root.peak.Veil, roblox.Instance.new("Part")
		foot.Parent = w.body
		w.handler(veil, "Touched")(foot)
		t.expect(#w.fired == 0, "a locked gate's veil does nothing")
		w.attrs.Zone_peak, w.clock = true, GateMount.REST
		w.handler(veil, "Touched")(foot)
		w.handler(veil, "Touched")(foot)
		t.expect(table.concat(w.fired, ",") == "EnterZone,GateUsed", "one flight and its funnel")
		w.clock += GateMount.REST
		w.handler(veil, "Touched")(roblox.Instance.new("Part"))
		t.expect(#w.fired == 2, "someone else's part is ignored")
		w.removed:Fire(w.root.peak)
		t.expect(w.handler(veil, "Touched") == nil, "streamed out: the touch is disconnected")
	end)
end
