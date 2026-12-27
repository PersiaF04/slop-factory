--!strict
-- PerkStrings (#1179): the kite strings between the perk tree's kites. Each string is a few
-- straight pieces along PerkTree.curve, made once and re-hung on every refresh: a string to a
-- locked perk hangs slack and pale, and pulls taut and inked once every perk it needs opens.
--
--   local strings = PerkStrings.new(env, Config, strip, centre) -- centre(id) -> { x, y } px
--   strings.hang(data)                                          -- data.perkTree levels

local PerkStrings = {}

PerkStrings.SAG = { locked = 16, open = 3 } -- px a string hangs at its middle
PerkStrings.WIDTH = { locked = 2, open = 3 } -- px
PerkStrings.SEGMENTS = 6 -- straight pieces per string

export type Env = {
	rbx: any, -- Instance/UDim2/Vector2/Color3
	theme: any, -- ReplicatedStorage.Simulator.Theme
	tree: any, -- ReplicatedStorage.Simulator.PerkTree
}

function PerkStrings.new(env: Env, config: any, parent: any, centre: (string) -> any)
	local rbx, PerkTree, tokens = env.rbx, env.tree, env.theme.base
	local strings = {}
	for _, node in PerkTree.nodes(config) do
		for _, need in node.needs or {} do
			table.insert(strings, { from = need, to = node, pieces = {} })
		end
	end
	local function piece(s: any, i: number): any
		local p = s.pieces[i]
		if not p then
			p = rbx.Instance.new("Frame")
			p.AnchorPoint, p.BorderSizePixel, p.Parent = rbx.Vector2.new(0.5, 0.5), 0, parent
			s.pieces[i] = p
		end
		return p
	end

	local out = {}
	function out.hang(data: any)
		for _, s in strings do
			local open = PerkTree.state(config, data, s.to) ~= "locked"
			local sag = if open then PerkStrings.SAG.open else PerkStrings.SAG.locked
			local width = if open then PerkStrings.WIDTH.open else PerkStrings.WIDTH.locked
			local pts = PerkTree.curve(centre(s.from), centre(s.to.id), sag, PerkStrings.SEGMENTS)
			for i = 1, #pts - 1 do
				local a, b, p = pts[i], pts[i + 1], piece(s, i)
				local dx, dy = b.x - a.x, b.y - a.y
				p.Size = rbx.UDim2.fromOffset(math.sqrt(dx * dx + dy * dy) + 1, width) -- device-check: ignore (a string piece)
				p.Position = rbx.UDim2.fromOffset((a.x + b.x) / 2, (a.y + b.y) / 2) -- device-check: ignore (in the tree canvas)
				p.Rotation = math.deg(math.atan2(dy, dx))
				p.BackgroundColor3 = rbx.Color3.fromHex(if open then tokens.ink else tokens.kraft)
				p.BackgroundTransparency = if open then 0 else 0.3
			end
		end
	end
	return out
end

return PerkStrings
