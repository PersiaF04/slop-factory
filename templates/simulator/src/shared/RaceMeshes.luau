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
	local ok, fresh = pcall(function()
		return assets:CreateMeshPartAsync(content.fromUri(part.MeshId))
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
	fresh.Parent = part.Parent
	part.Parent = nil
	return fresh
end

-- The pivot CFrame that seats a model's bounding-box top centre on a pad's top centre
-- (translation only — the mesh keeps its authored facing).
function RaceMeshes.seatAt(rbx: any, bbCf: any, bbSize: any, padCf: any, padY: number): any
	local top = (bbCf * rbx.CFrame.new(0, bbSize.Y / 2, 0)).Position
	local want = (padCf * rbx.CFrame.new(0, padY / 2, 0)).Position
	return bbCf + (want - top)
end

return RaceMeshes
