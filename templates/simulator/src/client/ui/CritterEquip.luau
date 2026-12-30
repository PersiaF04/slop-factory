--!strict
-- CritterEquip (#1756): the critters panel's equip surface — what one tap on a grid cell
-- asks the server. Drag-free by design: a tap sends exactly one remote — Equip to wear or
-- shed the critter, TradeOffer while a trade is open — and select mode (ui/CritterPick)
-- eats the tap first, so picking never equips. The client sends intents only; the server
-- writes the save and the next InventorySync repaints. Best team stays server-side too:
-- the tools strip's Equip Best chip fires EquipBest and shared/CritterShelf ranks.
--
--   local tap = CritterEquip.tapper(deps) -- deps: pick/trading/select/offer/fire
--   -- a cell's opts: onTap = tap(uid, item)

local CritterEquip = {}

export type Deps = {
	pick: (uid: string) -> boolean, -- select mode: true when the tap picked, not equipped
	trading: () -> any?, -- the open trade session, nil outside one
	select: (uid: string) -> (), -- focuses the tapped critter in the preview
	offer: (mine: { string }, uid: string) -> { string }, -- Rules.toggleOffer
	fire: (name: string, ...any) -> (), -- fires a RemoteEvent once
}

-- Binds a cell's uid and item into its no-arg onTap: one remote per tap, never a write.
function CritterEquip.tapper(deps: Deps): (uid: string, item: any) -> () -> ()
	return function(uid: string, item: any)
		return function()
			local trade = deps.trading()
			if not trade and deps.pick(uid) then
				return -- select mode (#1209): the tap picks, it never equips
			end
			deps.select(uid)
			if trade then
				deps.fire("TradeOffer", deps.offer(trade.mine, uid))
			else
				deps.fire("Equip", uid, not item.equipped)
			end
		end
	end
end

return CritterEquip
