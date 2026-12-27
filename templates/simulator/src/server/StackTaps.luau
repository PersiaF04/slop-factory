--!strict
-- StackTaps (#1206): the right-hand action stack's analytics. A tile tap sends a StackTap intent
-- naming its tile, and the server logs ActionStackOpened, valued at the tile's place in
-- shared/ActionStack.ORDER (1 Rebirth, 2 Quests, 3 Journey). A Rebirth tap the server's own save
-- can afford also logs ActionStackRebirthReady, which measures the ready glow's pull. That check
-- never trusts the client. Each tile logs at most once per COOLDOWN per player, and `leave`
-- drops the player's clock. It grants nothing: opening a card is all the tap does.
--
--   local taps = StackTaps.new({ analytics = analytics, order = ActionStack.ORDER,
--   	clock = os.clock, ready = function(data) return canRebirth(data) end })
--   remote("StackTap", { "enum(rebirth|quests|journey)" }, taps.tap)
--   Players.PlayerRemoving:Connect(taps.leave)

local StackTaps = {}

StackTaps.COOLDOWN = 2 -- seconds between two logged taps of one tile by one player

export type Deps = {
	analytics: any, -- framework Analytics: custom(player, name, value)
	order: { string }, -- shared/ActionStack.ORDER
	clock: () -> number,
	ready: (data: any) -> boolean, -- the save covers the next rebirth's cost
}

function StackTaps.new(deps: Deps)
	local last: { [any]: { [string]: number } } = {}
	local self = {}

	-- One StackTap intent; true when it was logged.
	function self.tap(player: any, data: any, tile: string): boolean
		local place = table.find(deps.order, tile)
		if not place then
			return false
		end
		local mine: { [string]: number } = last[player] or {}
		last[player] = mine
		local now = deps.clock()
		if mine[tile] and now - mine[tile] < StackTaps.COOLDOWN then
			return false
		end
		mine[tile] = now
		deps.analytics.custom(player, "ActionStackOpened", place)
		if tile == "rebirth" and deps.ready(data) then
			deps.analytics.custom(player, "ActionStackRebirthReady", 1)
		end
		return true
	end

	function self.leave(player: any)
		last[player] = nil
	end

	return self
end

return table.freeze(StackTaps)
