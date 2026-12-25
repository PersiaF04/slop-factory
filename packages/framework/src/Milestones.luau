--!strict
-- Server glue from moment marks to badges and leaderboards (#322). Subscribes to
-- `Moments.shared.onMark`, which fires whether or not a promo capture is recording, so
-- live servers award too. A badge is awarded (via `Badges`, so at most once) when the
-- player reaches its mark count; leaderboard stats write at most once per WRITE_EVERY
-- per player per board, never per frame.

local Moments = require("./Moments")

local Milestones = {}

export type Config = {
	badges: { { id: string, on: string, count: number? } }?,
	leaderboards: { { id: string, stat: string } }?,
}
export type Deps = {
	config: Config,
	saves: any, -- Saves instance: get(player) -> save data
	badges: any, -- Badges instance
	leaderboards: { [string]: any }?, -- board id -> Leaderboards instance
	moments: any?, -- defaults to Moments.shared
	now: (() -> number)?,
}

Milestones.WRITE_EVERY = 60 -- seconds between leaderboard writes per player per board

-- The stat value a board posts: the player's leaderstat when there is one, else the
-- save field the spec's `stat` names.
function Milestones.stat(player: any, data: any, stat: string): number
	local folder = player.FindFirstChild and player:FindFirstChild("leaderstats")
	local leaf = folder and folder:FindFirstChild(stat)
	if leaf then
		return leaf.Value
	end
	return data and data[stat] or 0
end

-- Subscribe to moment marks; badges count marks per player and kind, boards write the
-- player-throttled stat. Marks without a player only feed the capture timeline.
function Milestones.start(deps: Deps)
	local moments = deps.moments or Moments.shared
	local now = deps.now or os.clock
	local counts: { [any]: { [string]: number } } = {}
	local lastWrite: { [any]: { [string]: number } } = {}
	local boards: { [string]: any } = deps.leaderboards or {}
	local badgeDefs: { { id: string, on: string, count: number? } } = deps.config.badges or {}
	local boardDefs: { { id: string, stat: string } } = deps.config.leaderboards or {}

	moments.onMark(function(player: any, kind: string, _detail: string?)
		if player == nil then
			return
		end
		local data = deps.saves.get(player)
		local seen: { [string]: number } = counts[player] or {}
		counts[player] = seen
		seen[kind] = (seen[kind] or 0) + 1
		for _, badge in badgeDefs do
			local held = data and data.badges and data.badges[badge.id]
			if badge.on == kind and seen[kind] >= (badge.count or 1) and not held then
				deps.badges.award(player, data or {}, badge.id)
			end
		end
		local wrote: { [string]: number } = lastWrite[player] or {}
		lastWrite[player] = wrote
		for _, board in boardDefs do
			local at = now()
			if not wrote[board.id] or at - wrote[board.id] >= Milestones.WRITE_EVERY then
				local instance = boards[board.id]
				if instance then
					instance.submit(player.UserId, Milestones.stat(player, data, board.stat))
					wrote[board.id] = at
				end
			end
		end
	end)

	-- Call from PlayerRemoving so per-player state does not outlive the player.
	return {
		forget = function(player: any)
			counts[player] = nil
			lastWrite[player] = nil
		end,
	}
end

return Milestones
