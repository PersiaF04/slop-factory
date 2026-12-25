--!strict
-- Pure rng rules: published "1 in N" odds, luck stacking with a cap, and rolls with a pity
-- counter. data.dry counts rolls in a row below the pity rarity; data.potions holds the
-- expiry times of active luck potions. Shared by server and client (display only there).

local Rules = {}

-- Position of a rarity in the spec's list (1 is the most common).
function Rules.rank(config: any, rarity: string): number
	for index, entry in config.collection.rarities do
		if entry.name == rarity then
			return index
		end
	end
	error(`unknown rarity {rarity}`)
end

-- The pity roll's pool as a Collectibles spec: the pity rarity and every rarer one.
-- pity.after must be a whole number of rolls (1 would make every roll a pity roll).
function Rules.pitySpec(config: any): any
	local after = config.pity.after
	assert(type(after) == "number" and after >= 1 and after % 1 == 0, "bad pity.after")
	local floor = Rules.rank(config, config.pity.rarity)
	local rarities, items = {}, {}
	for index, rarity in config.collection.rarities do
		if index >= floor then
			table.insert(rarities, rarity)
		end
	end
	for _, item in config.collection.collectibles do
		if Rules.rank(config, item.rarity) >= floor then
			table.insert(items, item)
		end
	end
	return { rarities = rarities, collectibles = items }
end

-- "1 in N" rows for the in-game odds board, from (luck-boosted) weights.
-- The chance (0-1) of rolling `rarity` under `weights` (Odds.weights at the player's luck),
-- for the title-card rule (Style.showsTitleCard).
function Rules.chance(weights: { any }, rarity: string): number
	local total, mine = 0, 0
	for _, entry in weights do
		total += entry.weight
		mine += if entry.name == rarity then entry.weight else 0
	end
	return mine / total
end

function Rules.oneIn(weights: { any }): { { name: string, n: number, text: string } }
	local total = 0
	for _, rarity in weights do
		total += rarity.weight
	end
	local rows = {}
	for _, rarity in weights do
		local n = math.max(1, math.floor(total / rarity.weight + 0.5))
		table.insert(rows, { name = rarity.name, n = n, text = `{rarity.name} 1 in {n}` })
	end
	return rows
end

-- Current luck: 1 plus every unexpired potion's bonus, times owned luck passes, capped.
-- Expired potions are dropped from data.potions.
function Rules.luck(config: any, data: any, now: number, owns: (passId: number) -> boolean): number
	local active = {}
	for _, expiry in data.potions do
		if expiry > now then
			table.insert(active, expiry)
		end
	end
	data.potions = active
	local luck = 1 + #active * config.luck.potion.bonus
	for _, pass in config.monetization.passes do
		if owns(pass.id) and pass.perk.luck then
			luck *= pass.perk.luck
		end
	end
	return math.min(config.luck.max, luck)
end

-- The Luck Potion product's action: one more potion, running from `now`.
function Rules.grantPotion(config: any, data: any, now: number): boolean
	table.insert(data.potions, now + config.luck.potion.seconds)
	return true
end

-- One roll. `pools` = { all, pity } Collections (Collectibles.new of the collection and of
-- Rules.pitySpec); `draw(pool)` rolls one with server RNG and luck (Odds.roll). The roll
-- that would make data.dry reach pity.after draws from the pity pool; any result at or
-- above the pity rarity resets the counter. The item joins the collection index
-- (data.index[id] = times rolled).
function Rules.roll(config: any, pools: any, data: any, draw: (pool: any) -> any): any
	local pool = if data.dry + 1 >= config.pity.after then pools.pity else pools.all
	local item = draw(pool)
	if Rules.rank(config, item.rarity) >= Rules.rank(config, config.pity.rarity) then
		data.dry = 0
	else
		data.dry += 1
	end
	data.index[item.id] = (data.index[item.id] or 0) + 1
	return item
end

-- Equips a rolled wisp (one in the collection index); false if it was never rolled.
function Rules.equip(data: any, id: string): boolean
	if not data.index[id] or data.equipped == id then
		return false
	end
	data.equipped = id
	return true
end

-- After a roll, the new wisp is equipped when nothing is or it outranks the equipped one
-- (rarer, or as rare and worth more), so players always wear their best by default.
function Rules.better(config: any, collection: any, data: any, item: any): boolean
	local current = data.equipped and collection.byId[data.equipped]
	if not current then
		return true
	end
	local a, b = Rules.rank(config, item.rarity), Rules.rank(config, current.rarity)
	return a > b or (a == b and item.value > current.value)
end

-- Orbit effect colour per rarity rank, dull to bright (RGB 0-255); past the end, the last.
Rules.GLOW = {
	{ 200, 200, 200 },
	{ 105, 219, 124 },
	{ 77, 171, 247 },
	{ 204, 93, 232 },
	{ 255, 212, 59 },
}
function Rules.glow(config: any, rarity: string): { number }
	return Rules.GLOW[math.min(#Rules.GLOW, Rules.rank(config, rarity))]
end

-- HUD string table (English source text; Roblox translation matches it).
Rules.TEXT = { prompt = "Roll for a wisp!", roll = "Roll", on = "Auto: on", off = "Auto: off" }
function Rules.rolled(item: any): string
	return `You rolled {item.name} ({item.rarity})!`
end

-- HUD texts: the luck and pity readout, and a collection index entry (unrolled wisps stay
-- hidden but show their rarity; "* " marks the equipped one).
function Rules.status(config: any, luck: number, dry: number): string
	return `Luck x{luck}  Pity {dry}/{config.pity.after}`
end
function Rules.entry(item: any, count: number?, equipped: string?): string
	if not count then
		return `??? ({item.rarity})`
	end
	return `{if item.id == equipped then "* " else ""}{item.name} x{count}`
end

-- Server-wide show-off: a roll whose base chance (no luck) is at most ANNOUNCE (1%) is
-- announced to everyone else in the server, so a rare pull is social proof, not a private
-- moment. Base odds keep it rare however much luck the roller stacks.
Rules.ANNOUNCE = 0.01
function Rules.announces(config: any, rarity: string): boolean
	return Rules.chance(config.collection.rarities, rarity) <= Rules.ANNOUNCE
end
function Rules.announce(who: string, item: any): string
	return `{who} rolled {item.name} ({item.rarity})!`
end

-- Odds board rows: "Rare 1 in 50 (2.00%)" from Odds.rows (exactly 100%) and Rules.oneIn.
function Rules.board(rows: { any }, oneIn: { any }): { string }
	local texts = {}
	for index, row in rows do
		local pct = string.format("%d.%02d%%", row.hundredths // 100, row.hundredths % 100)
		table.insert(texts, `{oneIn[index].text} ({pct})`)
	end
	return texts
end

-- The Robux product with the potion action, if the game sells one.
function Rules.potionProduct(config: any): any?
	for _, product in config.monetization.products do
		if product.grant.action == "potion" then
			return product
		end
	end
	return nil
end

-- Rolls are free, but a Robux Luck Potion changes their odds, so while one is active the
-- roll is a paid random item (#320, docs/decisions.md). Without a save (the static odds gate)
-- it counts as paid whenever the game sells a potion.
function Rules.rollSources(config: any, data: any?, now: number?): { any }
	local paid = Rules.potionProduct(config) ~= nil
	if paid and data then
		paid = false
		for _, expiry in data.potions do
			paid = paid or expiry > (now :: number)
		end
	end
	return { { name = config.name, rarities = config.collection.rarities, paid = paid } }
end

-- A player may roll again once roll.seconds have passed since `last` (server clock).
function Rules.ready(config: any, last: number?, now: number): boolean
	return last == nil or now - last >= config.roll.seconds
end

-- Auto Roll is on when the player owns a pass with perk.autoRoll and has switched it on.
function Rules.autoRolls(config: any, on: boolean, owns: (passId: number) -> boolean): boolean
	for _, pass in config.monetization.passes do
		if on and pass.perk.autoRoll and owns(pass.id) then
			return true
		end
	end
	return false
end

-- Defaults for a new save.
function Rules.defaults(): { [string]: any }
	return { index = {}, dry = 0, potions = {} }
end

return Rules
