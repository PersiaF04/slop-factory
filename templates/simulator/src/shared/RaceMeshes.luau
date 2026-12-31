--!strict
-- RaceMeshes (#1756): the Blender-built race pieces live under
-- ReplicatedStorage.RaceMeshes as *.model.json stubs whose MeshId stays empty until the
-- art is uploaded from Studio. These helpers read that store and place the pieces;
-- every caller keeps a part fallback for an absent store or an empty MeshId.
local RaceMeshes = {}

-- The model's first MeshPart carrying a real MeshId, or nil while its stub is empty.
function RaceMeshes.ready(part: any): any?
	if part == nil then
		return nil
	end
	if part:IsA("MeshPart") and part.MeshId ~= "" then
		return part
	end
	for _, d in part:GetDescendants() do
		if d:IsA("MeshPart") and d.MeshId ~= "" then
			return d
		end
	end
	return nil
end

-- Rojo cannot write MeshSize, so its uploaded MeshParts render unscaled until the engine
-- rebuilds them. Swap `part` for CreateMeshPartAsync's full mesh, copying its look, physics,
-- tags and attributes; keep the Rojo part when the yield or asset read fails.
function RaceMeshes.rebuild(part: any, assets: any, content: any): any
	if not (assets and content and part:IsA("MeshPart") and part.MeshId ~= "") then
		return part
	end
	-- Fidelity is fixed at creation, so a Box or Hull stub passes its cheap collider along.
	local options = {}
	for _, key in { "CollisionFidelity", "RenderFidelity" } do
		pcall(function()
			options[key] = part[key]
		end)
	end
	local ok, fresh = pcall(function()
		return assets:CreateMeshPartAsync(content.fromUri(part.MeshId), options)
	end)
	if not (ok and fresh) then
		return part
	end
	for _, key in
		{
			"Name",
			"Size",
			"CFrame",
			"TextureID",
			"Color",
			"Material",
			"Transparency",
			"Anchored",
			"CanCollide",
			"CanQuery",
			"CanTouch",
			"CastShadow",
		}
	do
		pcall(function()
			fresh[key] = part[key]
		end)
	end
	for _, tag in part:GetTags() do
		fresh:AddTag(tag)
	end
	for key, value in part:GetAttributes() do
		fresh:SetAttribute(key, value)
	end
	local parent = part.Parent
	fresh.Parent = parent
	if parent and parent:IsA("Model") and parent.PrimaryPart == part then
		parent.PrimaryPart = fresh -- clones still pivot on the engine mesh, not the orphaned stub
	end
	part.Parent = nil
	return fresh
end

-- Every Rojo mesh store in ReplicatedStorage whose uploaded MeshParts need the rebuild
-- (#1164). ChosenMeshes is left out: the dune build rebuilds its rig itself. Stores whose
-- stubs still carry an empty MeshId cost nothing and rebuild once an id is filled.
RaceMeshes.STORES = table.freeze({
	"CloudMeshes",
	"DiveMeshes",
	"DroneMeshes",
	"EggMeshes",
	"KiteMeshes",
	"ObbyMeshes",
	"PetMeshes",
	"RaceMeshes",
	"RaidMeshes",
	"StarfallArena",
	"StarfallMeshes",
	"WurmMeshes",
})

-- AssetService and the Content constructor for `rebuild`, or nil off Roblox.
function RaceMeshes.api(): any?
	if not game then
		return nil
	end
	local ok, assets = pcall(game.GetService, game, "AssetService")
	local content = (getfenv(0) :: any).Content -- luau-lsp 1.32 predates the Content constructor
	return if ok and assets and content then { assets = assets, content = content } else nil
end

-- Rebuilds every uploaded MeshPart under `root`'s STORES through `rebuild`, so each loader
-- clones engine-scaled meshes. `tasks` (Roblox's task library) runs the reads side by side
-- and waits for them all; without it they run one after another. Returns the parts sent.
function RaceMeshes.rebuildStores(root: any, api: any?, tasks: any?): number
	if not (root and api) then
		return 0
	end
	local parts = {}
	for _, name in RaceMeshes.STORES do
		local store = root:FindFirstChild(name)
		for _, d in if store then store:GetDescendants() else {} do
			if d:IsA("MeshPart") and d.MeshId ~= "" then
				table.insert(parts, d)
			end
		end
	end
	local pending = #parts
	for _, part in parts do
		local function one()
			pcall(RaceMeshes.rebuild, part, api.assets, api.content) -- one bad part never stalls the wait
			pending -= 1
		end
		if tasks then
			tasks.spawn(one)
		else
			one()
		end
	end
	while tasks and pending > 0 do
		tasks.wait()
	end
	return #parts
end

-- The pivot CFrame that seats a model's bounding-box top centre on a pad's top centre
-- (translation only — the mesh keeps its authored facing).
function RaceMeshes.seatAt(rbx: any, bbCf: any, bbSize: any, padCf: any, padY: number): any
	local top = (bbCf * rbx.CFrame.new(0, bbSize.Y / 2, 0)).Position
	local want = (padCf * rbx.CFrame.new(0, padY / 2, 0)).Position
	return bbCf + (want - top)
end

return RaceMeshes
