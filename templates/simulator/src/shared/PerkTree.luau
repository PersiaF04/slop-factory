--!strict
-- The perk tree (#1179): spec `perkTree` nodes bought one level at a time with its currency.
-- Levels live in the save's `perkTree` (node id -> level) and survive rebirth. A node opens
-- once every node it `needs` has a level. Pure rules: the server buys, the client only draws.

local PerkTree = {}

-- What a level adds: `train` to the training multiplier, `luck` to egg luck.
PerkTree.EFFECTS = { train = true, luck = true }

export type Node = {
	id: string,
	name: string,
	effect: string,
	amount: number,
	max: number,
	cost: number,
	growth: number?,
	needs: { string }?,
}
export type State = "locked" | "available" | "maxed"

-- What is wrong with a `perkTree` block (empty when fine). Each node's `needs` names earlier
-- nodes only, so the tree has no loops and draws left to right.
function PerkTree.validate(spec: any, currencies: { string }): { string }
	local errors, seen = {}, {}
	if not table.find(currencies, spec.currency) then
		table.insert(errors, `currency: unknown {spec.currency}`)
	end
	for index, node in spec.nodes or {} do
		local path = `nodes[{index}]`
		if seen[node.id] then
			table.insert(errors, `{path}.id: duplicate {node.id}`)
		elseif not PerkTree.EFFECTS[node.effect] then
			table.insert(errors, `{path}.effect: unknown {node.effect}`)
		end
		for _, need in node.needs or {} do
			if not seen[need] then
				table.insert(errors, `{path}.needs: {need} is not an earlier node`)
			end
		end
		seen[node.id] = true
	end
	return errors
end

function PerkTree.nodes(config: any): { Node }
	return (config.perkTree and config.perkTree.nodes or {}) :: { Node }
end

function PerkTree.node(config: any, id: any): Node?
	for _, node in PerkTree.nodes(config) do
		if node.id == id then
			return node
		end
	end
	return nil
end

-- The saved level, clamped to the node's max (a spec may lower it after a save bought more).
function PerkTree.level(data: any, node: Node): number
	local level = data and data.perkTree and data.perkTree[node.id]
	return if type(level) == "number" then math.clamp(math.floor(level), 0, node.max) else 0
end

function PerkTree.state(config: any, data: any, node: Node): State
	if PerkTree.level(data, node) >= node.max then
		return "maxed"
	end
	for _, need in (node.needs or {}) :: { string } do
		local parent = PerkTree.node(config, need)
		if not parent or PerkTree.level(data, parent) == 0 then
			return "locked"
		end
	end
	return "available"
end

-- The next level's price: floor(cost * growth^level).
function PerkTree.cost(node: Node, level: number): number
	return math.floor(node.cost * (node.growth or 1) ^ level)
end

-- Buys the node's next level; the server's economy decides whether the player can pay.
function PerkTree.buy(config: any, economy: any, owner: any, data: any, id: any): (boolean, string?)
	local found = PerkTree.node(config, id)
	if not found then
		return false, "unknown"
	end
	local node = found :: Node
	local state = PerkTree.state(config, data, node)
	if state ~= "available" then
		return false, state
	end
	local level = PerkTree.level(data, node)
	local delta = {
		currency = config.perkTree.currency,
		amount = -PerkTree.cost(node, level),
		reason = "PerkTree",
	}
	local ok, reason = economy:apply(owner, data, delta)
	if ok then
		data.perkTree = data.perkTree or {}
		data.perkTree[node.id] = level + 1
	end
	return ok, reason
end

-- The summed bonus of one effect over every bought level.
function PerkTree.bonus(config: any, data: any, effect: string): number
	local total = 0
	for _, node in PerkTree.nodes(config) do
		if node.effect == effect then
			total += node.amount * PerkTree.level(data, node)
		end
	end
	return total
end

return PerkTree
