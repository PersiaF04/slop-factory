--!strict
-- GoMinigame (#1562): the Minigames panel's Go button, the server half. The client names only
-- an id; the server checks it against MinigameList for this game's Config and clock, then
-- moves the player itself: a CFrame move onto that minigame's pad or start in this place, or
-- a TeleportService hop to the dune or AFK place (the teleport GoAfk uses). A client position
-- is never read. One Go per player every COOLDOWN seconds. Deps are injected so specs run it.
local GoMinigame = {}
GoMinigame.COOLDOWN = 5

export type Deps = {
	config: any,
	list: any, -- shared/MinigameList
	state: () -> any, -- MinigameList.State: this place's id and the server's HurricaneAt
	spot: (id: string, player: Player) -> any?, -- where a pad minigame starts; nil until built
	move: (player: Player, cframe: any) -> boolean, -- false without a character
	places: { [string]: number? }, -- dune / afk place ids
	teleport: (placeId: number, player: Player) -> (),
}

function GoMinigame.new(deps: Deps)
	local last: { [Player]: number } = {}
	local self = {}

	-- One GoMinigame intent at the server's `now`. Returns ok and why not.
	function self.go(player: Player, id: any, now: number): (boolean, string?)
		local entry = type(id) == "string" and deps.list.find(deps.config, id, now, deps.state())
		if not entry then
			return false, "not in this game"
		elseif last[player] and now - last[player] < GoMinigame.COOLDOWN then
			return false, "too soon"
		elseif entry.go == "place" then
			local placeId = deps.places[entry.id]
			if not placeId or not entry.open then
				return false, "closed"
			end
			last[player] = now
			deps.teleport(placeId :: number, player) -- nil returned above
			return true
		end
		local cframe = deps.spot(entry.id, player)
		if not cframe then
			return false, "no pad yet"
		elseif not deps.move(player, cframe) then
			return false, "no character"
		end
		last[player] = now
		return true
	end

	function self.leave(player: Player)
		last[player] = nil
	end

	return self
end

return table.freeze(GoMinigame)
