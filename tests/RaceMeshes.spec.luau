-- RaceMeshes (#1756): the RaceMeshes store's stubs read nil until a MeshId uploads, and
-- the launch deck seats its bounding-box top on the pad's top.
local R = require("../templates/simulator/src/shared/RaceMeshes")
local roblox = require("@lune/roblox")
local fs = require("@lune/fs")

local function deck(meshId)
	local model = roblox.Instance.new("Model")
	local mesh = roblox.Instance.new("MeshPart")
	mesh.Name, mesh.MeshId, mesh.Parent = "Deck", meshId, model
	return model, mesh
end

return function(t)
	t.test("ready returns nil for an absent or empty stub, the part once uploaded", function()
		t.expect(R.ready(nil) == nil, "no store, no mesh")
		local model, mesh = deck("")
		t.expect(R.ready(model) == nil, "an empty MeshId stays a stub")
		mesh.MeshId = "rbxassetid://123"
		t.expect(R.ready(model) == mesh, "the first mesh with an id wins")
		t.expect(R.ready(mesh) == mesh, "a bare MeshPart reads too")
	end)

	t.test("rebuild swaps in the engine-scaled mesh and keeps its face", function()
		local rig = roblox.Instance.new("Model")
		local part = roblox.Instance.new("MeshPart")
		part.Name, part.MeshId, part.Size = "Head", "rbxassetid://123", roblox.Vector3.new(2, 3, 4)
		part.CFrame, part.TextureID, part.Transparency =
			roblox.CFrame.new(4, 5, 6), "rbxassetid://tex", 0.2
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow =
			true, false, false, false, false
		part.Parent, part.CollisionFidelity = rig, roblox.Enum.CollisionFidelity.Box
		rig.PrimaryPart = part -- hatch/defence placement pivots must follow the swapped mesh
		part:AddTag("Pulse")
		part:SetAttribute("speed", 1.3)
		local made = roblox.Instance.new("MeshPart")
		local assets = {
			CreateMeshPartAsync = function(_, content, options)
				t.expect(content == "content:rbxassetid://123", "the mesh content uri")
				t.expect(
					options.CollisionFidelity == roblox.Enum.CollisionFidelity.Box,
					"the stub's collision fidelity"
				)
				return made
			end,
		}
		local content = {
			fromUri = function(id)
				return "content:" .. id
			end,
		}
		local fresh = R.rebuild(part, assets, content)
		t.expect(fresh == made and fresh.Parent == rig and part.Parent == nil, "swapped")
		t.expect(rig.PrimaryPart == fresh, "the model pivot follows the replacement")
		t.expect(
			fresh.Size == part.Size
				and fresh.CFrame == part.CFrame
				and fresh.TextureID == "rbxassetid://tex",
			"size, pose and texture kept"
		)
		t.expect(fresh:HasTag("Pulse") and fresh:GetAttribute("speed") == 1.3, "tag and attribute")
	end)

	t.test("a failed rebuild keeps the Rojo part", function()
		local part = roblox.Instance.new("MeshPart")
		part.MeshId = "rbxassetid://123"
		local assets = {
			CreateMeshPartAsync = function()
				error("no asset", 0)
			end,
		}
		t.expect(R.rebuild(part, assets, {
			fromUri = function(id)
				return id
			end,
		}) == part, "the original stays")
	end)

	t.test("rebuildStores covers every uploaded mesh store but the Chosen's", function()
		local stores = {}
		for _, dir in fs.readDir("games/kite-rush/assets") do
			if fs.isDir(`games/kite-rush/assets/{dir}`) and dir ~= "ChosenMeshes" then
				stores[dir] = true
			end
		end
		for _, name in R.STORES do
			t.expect(stores[name], `{name} is a Kite Rush asset store`)
			stores[name] = nil
		end
		t.expect(next(stores) == nil, `missing from STORES: {next(stores)}`)
	end)

	t.test("rebuildStores rebuilds uploaded meshes and skips empty ids", function()
		local root = roblox.Instance.new("Folder")
		local function store(name, ids)
			local folder = roblox.Instance.new("Folder")
			folder.Name, folder.Parent = name, root
			for i, id in ids do
				local model = deck(id)
				model.Name, model.Parent = `M{i}`, folder
			end
		end
		store("PetMeshes", { "rbxassetid://1", "rbxassetid://2" })
		store("ObbyMeshes", { "", "" }) -- not uploaded yet: a no-op until an id lands
		store("ChosenMeshes", { "rbxassetid://3" }) -- the dune build rebuilds its own rig
		local asked, queue = {}, {}
		local api = {
			assets = {
				CreateMeshPartAsync = function(_, uri)
					table.insert(asked, uri)
					local made = roblox.Instance.new("MeshPart")
					made.MeshId = uri -- the engine's part carries its mesh
					return made
				end,
			},
			content = {
				fromUri = function(id)
					return id
				end,
			},
		}
		local tasks = {
			spawn = function(fn)
				table.insert(queue, fn)
			end,
			wait = function()
				table.remove(queue, 1)()
			end,
		}
		t.expect(R.rebuildStores(root, api, tasks) == 2 and #queue == 0, "both reads awaited")
		table.sort(asked)
		t.expect(asked[1] == "rbxassetid://1" and asked[2] == "rbxassetid://2", "uploaded only")
		t.expect(R.rebuildStores(root, nil) == 0, "no AssetService, nothing to do")
		root.ObbyMeshes.M1.Deck.MeshId = "rbxassetid://9"
		t.expect(R.rebuildStores(root, api) == 3, "a filled id rebuilds on the next pass")
	end)

	t.test("the server rebuilds the stores before any loader reads them", function()
		local init = fs.readFile("templates/simulator/src/server/init.server.luau")
		local pass = string.find(init, "RaceMeshes.rebuildStores(ReplicatedStorage", 1, true)
		t.expect(pass ~= nil, "init.server runs the shared pass")
		for _, loader in { "Dune).start", "WorldServer).start", "DressingServer).start" } do
			local at = string.find(init, loader, 1, true)
			t.expect(at and pass < at, `the pass runs before {loader}`)
		end
		local function walk(dir)
			for _, name in fs.readDir(dir) do
				local path = `{dir}/{name}`
				if fs.isDir(path) then
					walk(path)
				elseif name ~= "RaceMeshes.luau" and string.match(name, "%.luau$") then
					local src = fs.readFile(path)
					t.expect(
						not string.find(src, "CreateMeshPartAsync", 1, true),
						`{path} rebuilds alone`
					)
				end
			end
		end
		walk("templates/simulator/src") -- one shared rebuild, never a copy per loader
	end)

	t.test("seatAt puts the bounding-box top centre on the pad's top centre", function()
		local rbx = { CFrame = roblox.CFrame }
		local bbCf = roblox.CFrame.new(10, 20, 30)
		local bbSize = roblox.Vector3.new(60, 8, 40)
		local padCf = roblox.CFrame.new(-42, 0.5, 0)
		local pivot = R.seatAt(rbx, bbCf, bbSize, padCf, 1)
		-- The bb's top centre was (10,24,30); the pad's top centre is (-42,1,0).
		local top = (pivot * roblox.CFrame.new(0, bbSize.Y / 2, 0)).Position
		t.expect(
			math.abs(top.X + 42) < 1e-6 and math.abs(top.Y - 1) < 1e-6 and math.abs(top.Z) < 1e-6,
			`seated at ({top.X}, {top.Y}, {top.Z})`
		)
	end)
end
