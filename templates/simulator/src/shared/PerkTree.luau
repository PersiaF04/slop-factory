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

return PerkTree
