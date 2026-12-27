-- Place budgets (#1569, beta epic #1562): each game's `map/<Name>.rbxm` is the shipped
-- world its places run (hub, AFK and event places all publish the one build), so the
-- world is what a low-end phone must hold. This deserializes every map and counts
-- instances, BaseParts and texture-bearing nodes against the table below. Going over
-- a budget fails the suite — raise one only with a reason on the issue.
--
-- KiteRushMap today: ~33k instances, ~32k parts, ~225 texture nodes, on a 2,000-stud
-- quilt — headroom for event dressing, not another map's worth.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

-- Node classes that pin a texture or mesh in memory (pixels live behind asset ids, so
-- the node count is the honest proxy lune can measure).
local TEXTURE_NODES = {
	Decal = true,
	Texture = true,
	SpecialMesh = true,
	MeshPart = true,
	SurfaceAppearance = true,
	ParticleEmitter = true,
	Trail = true,
	Beam = true,
	ImageLabel = true,
	ImageButton = true,
	ViewportFrame = true,
	Highlight = true,
}

local BUDGETS: { [string]: { instances: number, parts: number, textures: number } } = {
	["kite-rush"] = { instances = 40000, parts = 40000, textures = 300 },
}

local function count(map: any): { instances: number, parts: number, textures: number }
	local c = { instances = 0, parts = 0, textures = 0 }
	local function walk(node: any)
		c.instances += 1
		if node:IsA("BasePart") then
			c.parts += 1
		end
		if TEXTURE_NODES[node.ClassName] then
			c.textures += 1
		end
		for _, child in node:GetChildren() do
			walk(child)
		end
	end
	walk(map)
	return c
end

return function(t)
	local games = {}
	for _, slug in fs.readDir("games") do
		local dir = `games/{slug}/map`
		if fs.isDir(dir) then
			for _, file in fs.readDir(dir) do
				if string.match(file, "%.rbxm$") then
					table.insert(games, { slug = slug, file = file, path = `{dir}/{file}` })
				end
			end
		end
	end
	t.expect(#games > 0, "at least one game ships a map")

	for _, map in games do
		local name = string.match(map.file, "^(.+)%.rbxm$")
		t.test(`{map.slug}/{name} fits its place budget`, function()
			local model = roblox.deserializeModel(fs.readFile(map.path))[1]
			t.expect(model ~= nil, `deserialize {map.path}`)
			local c = count(model)
			local budget = BUDGETS[map.slug]
			t.expect(budget ~= nil, `no budget row for {map.slug}`)
			local b = budget :: any
			print(
				`budget: {map.slug}/{name} instances {c.instances}/{b.instances},`
					.. ` parts {c.parts}/{b.parts}, textures {c.textures}/{b.textures}`
			)
			t.expect(c.instances <= b.instances, `instances {c.instances} over {b.instances}`)
			t.expect(c.parts <= b.parts, `parts {c.parts} over {b.parts}`)
			t.expect(c.textures <= b.textures, `textures {c.textures} over {b.textures}`)
		end)
	end

	t.test("the budget scan really counts what it claims", function()
		local c = count(roblox.Instance.new("Part"))
		t.expect(c.instances == 1 and c.parts == 1 and c.textures == 0)
		t.expect(TEXTURE_NODES.Texture and not TEXTURE_NODES.Folder, "texture classes")
	end)
end
