--!strict
-- GoMinigame (#1562): the Minigames panel's Go button, the server half. The client names only
-- an id; the server checks it against MinigameList for this game's Config and clock, then
-- moves the player itself: a CFrame move onto that minigame's pad or start in this place, or
-- a TeleportService hop to the dune or AFK place (the teleport GoAfk uses). A client position
-- is never read. One Go per player every COOLDOWN seconds. Deps are injected so specs run it.
-- Every Go answers with a GoReply (#1756 C1): a refusal names its reason code and, where it
-- has one, the seconds left (cooldown, or until a closed window opens) or the zone to unlock,
-- so the client can say why instead of nothing happening.
local GoMinigame = {}
GoMinigame.COOLDOWN = 5
-- Each pad minigame's part or model by name (the obby's is its chest; it starts at Step1), and
-- the sky-wide ones that land on the train pad. The raid prefers the tagged Sovereign Fortress.
GoMinigame.PADS = {
	dive = "DiveJumpPad",
	race = "RacePad",
	pinata = "StormPinata",
	raid = "RaidDeck",
	defence = "DefencePad",
	obby = "ObbyChest",
	gust = "CatchSpawn", -- the Starfall Bowl's moon-gate pad (#1807)
} :: { [string]: string }
GoMinigame.SKY = { rings = true, tangle = true, rush = true, hurricane = true } :: {
	[string]: boolean,
}

-- Where a pad minigame starts in the live world, a CFrame, or nil until it is built. `world`
-- finds a part by name, the first instance with a tag, or a map marker's CFrame.
function GoMinigame.spot(id: string, world: any): any?
	local name, at = GoMinigame.PADS[id], nil
	if id == "raid" then
		at = world.tagged("SovereignFortress") or world.find(name)
	elseif id == "obby" then
		local chest = world.find(name)
		at = chest and chest.Parent:FindFirstChild("Step1")
	elseif name then
		at = world.find(name)
	end
	return if at then at:GetPivot() elseif GoMinigame.SKY[id] then world.marker("TrainPad") else nil
end

export type Why = "missing" | "cooldown" | "closed" | "locked" | "nopad" | "nochar"
export type GoReply = { ok: boolean, id: string?, why: Why?, left: number?, unlock: string? }

export type Deps = {
	config: any,
	list: any, -- shared/MinigameList
	state: () -> any, -- MinigameList.State: this place's id and the server's HurricaneAt
	spot: (id: string, player: Player) -> any?, -- where a pad minigame starts; nil until built
	move: (player: Player, cframe: any) -> boolean, -- false without a character
	places: { [string]: number? }, -- dune / afk place ids
	teleport: (placeId: number, player: Player) -> (),
	entered: ((player: Player, id: string) -> ())?, -- Tutorials.enter: a first entry (#1611)
	locked: ((id: string, player: Player) -> string?)?, -- the zone a minigame waits behind, or nil
}

function GoMinigame.new(deps: Deps)
	local last: { [Player]: number } = {}
	local self = {}

	-- One GoMinigame intent at the server's `now`: ok, the reason code, and the full GoReply.
	function self.go(player: Player, id: any, now: number): (boolean, Why?, GoReply)
		local function no(
			why: Why,
			extra: { left: number?, unlock: string? }?
		): (boolean, Why?, GoReply)
			local e: { left: number?, unlock: string? } = extra or { left = nil, unlock = nil }
			return false,
				why,
				{
					ok = false,
					id = if type(id) == "string" then id else nil,
					why = why,
					left = e.left,
					unlock = e.unlock,
				}
		end
		local entry = type(id) == "string" and deps.list.find(deps.config, id, now, deps.state())
		if not entry then
			return no("missing")
		elseif last[player] and now - last[player] < GoMinigame.COOLDOWN then
			return no("cooldown", { left = GoMinigame.COOLDOWN - (now - last[player]) })
		elseif entry.go == "place" then
			local placeId = deps.places[entry.id]
			if not placeId or not entry.open then
				return no("closed", { left = if entry.open then nil else entry.left })
			end
			last[player] = now
			deps.teleport(placeId :: number, player) -- nil returned above
			return true, nil, { ok = true, id = entry.id }
		end
		local zone = deps.locked and deps.locked(entry.id, player)
		if zone then
			return no("locked", { unlock = zone })
		end
		local cframe = deps.spot(entry.id, player)
		if not cframe then
			return no("nopad")
		elseif not deps.move(player, cframe) then
			return no("nochar")
		end
		last[player] = now
		if deps.entered then
			deps.entered(player, entry.id)
		end
		return true, nil, { ok = true, id = entry.id }
	end

	function self.leave(player: Player)
		last[player] = nil
	end

	return self
end

return table.freeze(GoMinigame)
