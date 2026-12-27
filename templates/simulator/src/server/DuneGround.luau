--!strict
-- What the sand does (#1017). Wurm-Tremors: while the Wurm is out, standing on sand slows a
-- player to `tremor.slow` x for `tremor.seconds` s (never lethal), then walking speed comes back.
-- Don't Touch the Floor: airborne travel adds up across a run until the player touches sand;
-- a run longer than their best so far moves the sandGlide quest step by the difference.
-- Pure over per-player state; the dune server feeds each 0.1 s poll.
local DuneGround = {}

DuneGround.MAX_STEP = 25 -- studs one 0.1 s poll can glide: a bigger jump in position is ignored

export type Deps = {
	event: any, -- the dune event
	slow: (player: any, factor: number?) -> (), -- scale walk speed, nil restores it
	notify: (player: any, kind: string) -> (),
	progress: (player: any, data: any, kind: string, amount: number) -> (),
	best: (player: any, data: any) -> number, -- the sandGlide step's saved progress
}

function DuneGround.new(deps: Deps)
	local tremor = deps.event.tremor or { slow = 0.5, seconds = 2 }
	local slowed: { [any]: number } = {} -- the time each slowed player's tremor ends
	local runs: { [any]: { at: any?, run: number } } = {}
	local self = {}

	-- One poll: `floor` is "air", "sand" or "rock" under the player.
	function self.step(
		player: any,
		data: any,
		pos: any,
		floor: string,
		wurmOut: boolean,
		now: number,
		life: any?
	)
		if slowed[player] and now >= slowed[player] then
			slowed[player] = nil
			deps.slow(player, nil)
		elseif wurmOut and floor == "sand" and not slowed[player] then
			slowed[player] = now + tremor.seconds
			deps.slow(player, tremor.slow)
			deps.notify(player, "tremor")
		end
		local state: any = runs[player] or { at = nil, run = 0, life = life }
		runs[player] = state
		if state.life ~= life then -- a respawn: the old body's last spot is no glide
			state.at, state.run, state.life = nil, 0, life
		end
		if floor == "sand" then
			state.at, state.run = nil, 0
		elseif floor == "air" then
			local step = if state.at
				then math.sqrt((pos.X - state.at.X) ^ 2 + (pos.Z - state.at.Z) ^ 2)
				else 0
			state.run += if step <= DuneGround.MAX_STEP then step else 0 -- that far is no glide
			state.at = pos
			local best = deps.best(player, data)
			if state.run > best then
				deps.progress(player, data, "sandGlide", math.floor(state.run - best))
			end
		else
			state.at = nil -- a mesa landing keeps the run but adds nothing
		end
		return slowed[player] ~= nil
	end

	function self.forget(player: any)
		slowed[player], runs[player] = nil, nil
	end
	return self
end

return DuneGround
