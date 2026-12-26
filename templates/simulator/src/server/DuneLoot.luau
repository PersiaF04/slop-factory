--!strict
-- Spice-Wind thermals and mesa chests (#1017). A player gliding through a thermal column is
-- paid `earn.thermal` Spice once per Rules.THERMAL.gap s per column (the lift itself is the
-- kite client's), and each mesa's hidden chest opens once a visit for `earn.chest`. Both feed
-- the questline (thermals, mesaChests) and the HUD's notice line. Server-owned: `ride` and
-- `open` are pure over per-player state so specs drive them; `start` polls and wires prompts.
local DuneLoot = {}

DuneLoot.POLL = 0.25

export type Deps = {
	config: any, -- the dune view
	rules: any,
	thermals: { { number } }, -- DuneWorld.THERMALS
	radius: number,
	pay: (player: any, data: any, amount: number, reason: string) -> boolean,
	progress: (player: any, data: any, kind: string, amount: number) -> (),
	notify: (player: any, kind: string, amount: number) -> (),
}

function DuneLoot.new(deps: Deps)
	local earn = deps.config.event.earn or {}
	local rode: { [any]: { [number]: number } } = {}
	local opened: { [any]: { [number]: boolean } } = {}
	local self = {}

	-- One poll of an airborne player at `pos`: credits a ride for the column they glide in.
	function self.ride(player: any, data: any, pos: any, airborne: boolean, now: number): boolean
		rode[player] = rode[player] or {}
		for i, th in deps.thermals do
			local last = rode[player][i] or -math.huge
			local inside = deps.rules.inThermal(pos, th[1], th[2], th[3], deps.radius)
			if airborne and inside and now - last >= deps.rules.THERMAL.gap then
				rode[player][i] = now
				if deps.pay(player, data, earn.thermal or 0, "Gameplay") then
					deps.progress(player, data, "thermals", 1)
					deps.notify(player, "thermal", earn.thermal)
				end
				return true
			end
		end
		return false
	end

	-- A mesa chest's prompt: pays once per chest per visit.
	function self.open(player: any, data: any, index: number): boolean
		opened[player] = opened[player] or {}
		if opened[player][index] or not deps.pay(player, data, earn.chest or 0, "Gameplay") then
			return false
		end
		opened[player][index] = true
		deps.progress(player, data, "mesaChests", 1)
		deps.notify(player, "chest", earn.chest)
		return true
	end

	function self.forget(player: any)
		rode[player], opened[player] = nil, nil
	end
	return self
end

return DuneLoot
