--!strict
-- GateMount (#1193, part of #1175): dresses each zone gate as it streams in (GateWorld tags it
-- ZoneGates.TAG) with a pooled GateCard set over its keystone, and pools the set again when the
-- gate streams out: sets are built once, never per frame. The prompt only fires the UnlockZone
-- and EnterZone intents, which the server checks (GateUsed is an analytics funnel step).
-- `d.rules`, `d.hues` and `d.theme` are ZoneGates, ZoneTheme and Theme; `env.rbx` the engine.
local GateCard = require("./GateCard")

local GateMount = {}

function GateMount.mount(env: any, d: any)
	local rules, hues, theme = d.rules, d.hues, d.theme
	local config, player, rbx = d.config, d.player, env.rbx
	local on = d.on -- on(node, event, fn): node[event]:Connect(fn); specs pass a recorder
		or function(node: any, event: string, fn: (...any) -> ()): any
			return node[event]:Connect(fn)
		end
	local zones = {}
	for _, zone in rules.zones(config) do
		zones[zone.id] = zone
	end
	local pool, live = {}, {}
	local function fire(name: string, ...: any)
		local remote = d.remotes:FindFirstChild(name)
		if remote then
			remote:FireServer(...)
		end
	end
	local function view(zone: any): any
		return {
			open = player:GetAttribute(`Zone_{zone.id}`) == true,
			balance = d.have(config.train.currency),
			rebirths = player:GetAttribute("Rebirths") or 0,
		}
	end
	local function draw(set: any)
		local zone = set.zone
		local v = view(zone)
		local state = rules.state(zone, v)
		local c = rules.card(zone, state, v, config.train.currency, d.abbreviate)
		if set.drawn ~= `{state}|{c.needs}` then -- the balance moves every tap: redraw on change
			set.drawn = `{state}|{c.needs}`
			GateCard.show(rbx, theme, set, c, state, hues.hue(config, zone.id))
			set.prompt.Enabled = state == "open" or state == "ready"
		end
		return state
	end
	local function use(set: any)
		local state = set.zone and draw(set)
		if state == "ready" then
			fire("UnlockZone", set.zone.id)
			fire("EnterZone", set.zone.id) -- as the shop does: buy, then go
			fire("GateUsed", "unlock")
		elseif state == "open" then
			fire("EnterZone", set.zone.id)
			fire("GateUsed", "travel")
		end
	end
	local function attach(gate: any)
		local zone, keystone = zones[gate:GetAttribute("Zone")], gate:FindFirstChild("Keystone")
		if not zone or live[zone.id] or not keystone then
			return
		end
		local set: any = table.remove(pool)
		if not set then
			set = GateCard.new(rbx, theme, d.phone, nil)
			local made = set
			on(set.prompt, "Triggered", function() -- the set outlives its gates: never disconnected
				use(made)
			end)
		end
		set.zone, set.drawn, set.gate = zone, nil, gate
		set.card.Adornee, set.card.Parent, set.card.Enabled = keystone, d.gui, true
		set.spark.Parent = keystone -- the prompt waits in the opening (the keystone is out of reach)
		set.prompt.Parent = gate:FindFirstChild("Veil") or keystone
		live[zone.id] = set -- by zone: one gate per zone
		draw(set)
	end
	local function detach(gate: any)
		local id = gate:GetAttribute("Zone")
		local set = id and live[id]
		if set and set.gate == gate then
			live[id] = nil
			-- Off PlayerGui until reused (its Adornee is re-pointed then; the pool is one per gate)
			set.card.Enabled, set.card.Parent = false, nil
			set.prompt.Parent, set.spark.Parent, set.zone, set.gate = nil, nil, nil, nil
			table.insert(pool, set)
		end
	end
	local api = {}
	function api.refresh() -- on the balance, Rebirths or any Zone_ attribute
		for _, set in live do
			draw(set)
		end
	end
	function api.live(): number
		local n = 0
		for _ in live do
			n += 1
		end
		return n
	end
	for _, gate in d.collection:GetTagged(rules.TAG) do
		attach(gate)
	end
	d.collection:GetInstanceAddedSignal(rules.TAG):Connect(attach) -- streamed in
	d.collection:GetInstanceRemovedSignal(rules.TAG):Connect(detach) -- streamed out
	api.refresh()
	return table.freeze(api)
end

return table.freeze(GateMount)
