--!strict
-- Pure HUD model for the collector client: which rows to list and which buttons are live.
-- The client only displays these and sends intents; the server re-checks everything.

local Rules = require("./Rules")

local View = {}

local function label(collection: any, id: string): string
	local character = collection.byId[id]
	return if character then `{character.name} ({character.rarity})` else id
end

-- Live belt offers, cheapest first, with whether the player can buy one: the cash covers its
-- price and they have the rebirths its spec `rebirths` gate needs (else the row names it).
function View.belt(
	collection: any,
	offers: any,
	now: number,
	cash: number,
	rebirths: number?
): { any }
	local rows = {}
	for uid, offer in offers do
		local character = collection.byId[offer.id]
		local price, needs = character.value, character.rebirths or 0
		if offer.expires > now then
			local locked = needs > (rebirths or 0)
			local cost = if locked then `Rebirth {needs}` else `${price}`
			local text = `{label(collection, offer.id)}  {cost}`
			local canBuy = not locked and cash >= price
			table.insert(rows, { uid = uid, text = text, price = price, canBuy = canBuy })
		end
	end
	table.sort(rows, function(a, b)
		return a.price < b.price or (a.price == b.price and a.uid < b.uid)
	end)
	return rows
end

-- The player's characters by name, placed ones first.
function View.inventory(collection: any, items: any): { any }
	local rows = {}
	for uid, item in items do
		local text = label(collection, item.id)
		table.insert(rows, { uid = uid, text = text, placed = item.equipped })
	end
	table.sort(rows, function(a, b)
		return (a.placed and not b.placed) or (a.placed == b.placed and a.text < b.text)
	end)
	return rows
end

-- Another player's base the local player stands in (within `range` of its centre).
function View.baseAt(bases: any, me: string, x: number, z: number, range: number): string?
	for userId, base in bases do
		local bx, bz = Rules.baseCenter(base.plot)
		if userId ~= me and math.sqrt((x - bx) ^ 2 + (z - bz) ^ 2) <= range then
			return userId
		end
	end
	return nil
end

-- What can be grabbed from a base: placed, not already carried, and nothing while locked.
function View.grabbable(collection: any, base: any): { any }
	local rows = {}
	for uid, id in if base.locked then {} else base.placed do
		if not base.carried[uid] then
			table.insert(rows, { uid = uid, text = `Grab {label(collection, id)}` })
		end
	end
	table.sort(rows, function(a, b)
		return a.uid < b.uid
	end)
	return rows
end

-- Trade panel from the server's TradeSync state: your stored characters (tap to offer or
-- take back; placed ones can't be traded), the other side's offer and who has confirmed.
function View.trade(collection: any, items: any, state: any): any
	local offered, mine = {}, {}
	for _, uid in state.mine do
		offered[uid] = true
	end
	for _, row in View.inventory(collection, items) do
		if not row.placed then
			local text = if offered[row.uid] then `[x] {row.text}` else row.text
			table.insert(mine, { uid = row.uid, text = text, offered = offered[row.uid] == true })
		end
	end
	local theirs = {}
	for _, id in state.theirs do
		table.insert(theirs, label(collection, id))
	end
	local you, them = state.confirmed[1], state.confirmed[2]
	local status = if you
		then "Waiting for them"
		elseif them then "They confirmed"
		else "Confirm when ready"
	return { mine = mine, theirs = table.concat(theirs, ", "), status = status }
end

local function wait(goal: any, cash: string): string
	if goal.seconds == 0 then
		return "ready"
	elseif not goal.seconds then
		return `{goal.cost} {cash}`
	end
	return if goal.seconds < 60 then `{goal.seconds}s` else `{math.ceil(goal.seconds / 60)} min`
end

-- The HUD's two goal lines from Rules.goals: the next buy, then the rebirth and the next
-- rebirth-gated character (the index once none is left).
function View.goals(goals: any, cash: string): (string, string)
	local index =
		`Index {goals.found}/{goals.total} ({math.floor(goals.found / goals.total * 100)}%)`
	local short = if goals.next
		then `Next: {goals.next.name} ({wait(goals.next, cash)})`
		else `Base maxed: rebirth`
	local unlock = goals.unlock
	local later = if unlock then `{unlock.name} at rebirth {unlock.rebirths}` else index
	return short, `Rebirth: {wait(goals.rebirth, cash)} · {later}`
end

-- Feedback kind (#295 game feel) for a server-confirmed moment (the Fx remote): a non-Common
-- character in is a wow, losing one (stolen, or tagged while carrying) a funny-fail wobble.
function View.fx(collection: any, action: string, id: string?): string
	local character = id and collection.byId[id]
	if action == "Steal" or action == "Tagged" or action == "Raspberry" then
		return "fail"
	elseif action == "Grab" then
		return "tap"
	elseif
		action == "Rebirth" or (character and character.rarity ~= collection.rarities[1].name)
	then
		return "wow"
	end
	return "reward"
end

-- The "while you were away" note shown on join.
function View.away(amount: number, cash: string): string
	return `While you were away your base earned {amount} {cash}`
end

-- The goal rail's queue (framework GoalRail) from Rules.goals: the next buy, then the
-- rebirth, each with the share of its cost in hand; with the base maxed, the rebirth and then
-- the index. Ids change when a goal does, so a reached goal celebrates and the next slides in.
function View.rail(goals: any, cash: string): { { id: string, text: string, progress: number } }
	local short, long = View.goals(goals, cash)
	local function share(goal: any): number
		return if goal.cost <= 0 then 1 else math.min(1, goals.cash / goal.cost)
	end
	local rebirth = share(goals.rebirth)
	local index = goals.found / goals.total
	return if goals.next
		then {
			{ id = `next:{goals.next.name}`, text = short, progress = share(goals.next) },
			{ id = `rebirth:{goals.rebirth.cost}`, text = long, progress = rebirth },
		}
		else {
			{ id = `rebirth:{goals.rebirth.cost}`, text = short, progress = rebirth },
			{ id = `index:{goals.found}`, text = long, progress = index },
		}
end

-- The rebirth button's label for the next rebirth's cost.
function View.rebirth(cost: number, currency: string): string
	return `Rebirth ({cost} {currency})`
end

-- The uids to offer after tapping `uid`: toggles it in or out of `current`.
function View.toggle(current: { string }, uid: string): { string }
	local nextOffer = table.clone(current)
	local index = table.find(nextOffer, uid)
	if index then
		table.remove(nextOffer, index)
	else
		table.insert(nextOffer, uid)
	end
	return nextOffer
end

-- Players within `range` of the local player, nearest first: who "Tag thief" aims at.
-- `others` lists { userId, offset } with the offset from the local player as { x, y, z }.
function View.inReach(others: { any }, range: number): { number }
	local near = {}
	for _, other in others do
		local x, y, z = table.unpack(other.offset)
		local distance = math.sqrt(x * x + y * y + z * z)
		if distance <= range then
			table.insert(near, { userId = other.userId, distance = distance })
		end
	end
	table.sort(near, function(a, b)
		return a.distance < b.distance
	end)
	local ids = {}
	for _, entry in near do
		table.insert(ids, entry.userId)
	end
	return ids
end

-- Visits (social.visits): button text for the visit bar.
View.VISIT = {
	visit = "Visit a base",
	setting = {
		everyone = "Visitors: everyone",
		friends = "Visitors: friends",
		nobody = "Visitors: nobody",
	},
}

return View
