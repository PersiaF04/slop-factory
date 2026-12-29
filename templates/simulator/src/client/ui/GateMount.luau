--!strict
-- GateMount (#1193, part of #1175): dresses each zone gate as it streams in (GateWorld tags it
-- ZoneGates.TAG) with a pooled GateCard set over its keystone, and pools the set again when the
-- gate streams out: sets are built once, never per frame. The prompt only fires the UnlockZone
-- and EnterZone intents, which the server checks (GateUsed is an analytics funnel step), and
-- so does walking through an open gate's veil. A gate that opens bursts through FxPool and
-- Motion (confetti, a pulse, the "Unlocked!" pop), so reduced motion and Lite gate it.
-- `d.rules`, `d.hues` and `d.theme` are ZoneGates, ZoneTheme and Theme; `env.rbx` the engine.
local GateCard = require("./GateCard")
local ZoneSource = require("./ZoneSource")

local GateMount = {}

GateMount.BURST = 8 -- confetti per unlock (FxPool caps a burst at 8)
GateMount.REST = 3 -- seconds between two veil flights, so standing in the veil flies once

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
	local pool, live, before = {}, {}, nil :: { [string]: boolean }?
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
			GateCard.show(rbx, theme, set, c, state, hues.hue(config, zone.biome or zone.id))
			set.prompt.Enabled = state == "open" or state == "ready"
		end
		return state
	end
	local function use(set: any)
		local state = set.zone and draw(set)
		if state == "ready" then
			fire("UnlockZone", set.zone.id)
			fire("EnterZone", set.zone.id) -- as the shop does: buy, then go
			fire("GateUsed", "unlock", set.zone.id)
		elseif state == "open" then
			fire("EnterZone", set.zone.id)
			fire("GateUsed", "travel", set.zone.id)
		end
	end
	local function attach(gate: any)
		local id = gate:GetAttribute("Zone")
		local zone, keystone =
			zones[id] or ZoneSource.byId(id, config), gate:FindFirstChild("Keystone")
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
		local veil, last = gate:FindFirstChild("Veil"), -math.huge
		set.touch = veil
			and on(veil, "Touched", function(hit: any)
				local now, body = d.now(), player.Character
				if body and hit:IsDescendantOf(body) and now - last >= GateMount.REST then
					last = now
					if draw(set) == "open" then
						use(set)
					end
				end
			end)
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
			if set.touch then
				set.touch:Disconnect()
			end
			set.prompt.Parent, set.spark.Parent, set.zone, set.gate, set.touch =
				nil, nil, nil, nil, nil
			table.insert(pool, set)
		end
	end
	local api = {}
	-- Redraws every gate in view: on the balance, Rebirths or any Zone_ attribute. The first full
	-- view (every Zone_ attribute replicated) is quiet, so zones owned on join never burst.
	function api.refresh()
		local now, full = {}, true
		for id in zones do
			local open = player:GetAttribute(`Zone_{id}`)
			now[id], full = open == true, full and open ~= nil
		end
		local opened = rules.opened(before, now)
		before = if full then now else before
		for _, set in live do
			draw(set)
			if table.find(opened, set.zone.id) then
				env.fx.particles(set.spark, GateMount.BURST)
				env.motion.scale(set.paper, "pulse")
				env.fx.pop(set.card.Adornee, rules.TEXT.opened)
			end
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
