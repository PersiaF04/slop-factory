--!strict
-- CloudMeshes (#1756): the Blender paper-craft clouds (tools/blender/clouds) live under
-- ReplicatedStorage.CloudMeshes as *.model.json stubs whose MeshId stays empty until the art
-- is uploaded from Studio. `swap` trades a builder's Ball cloud for its kind's mesh, keeping
-- the ball's place, name, tags and colour; a collidable ball stays as the invisible collider. With no store or an empty stub it leaves the
-- ball standing, so nothing changes until the upload.
local RaceMeshes = if game
	then require(game:GetService("ReplicatedStorage").Simulator.RaceMeshes)
	else require("./RaceMeshes")

local CloudMeshes = {}

-- Each kind's prototype in the store.
CloudMeshes.KINDS = table.freeze({
	small = "PuffSmall",
	medium = "PuffMedium",
	large = "PuffLarge",
	cirrus = "Cirrus",
	island = "IslandBase",
	storm = "Storm",
})

-- ReplicatedStorage.CloudMeshes, nil outside Kite Rush and under Lune (specs swap this out).
function CloudMeshes.store(): any?
	return if game then game:GetService("ReplicatedStorage"):FindFirstChild("CloudMeshes") else nil
end

-- Replaces `ball` with `kind`'s uploaded mesh, scaled to `width` studs along X (the ball's by
-- default). `tint` drops the palette texture for the ball's flat colour. Returns the part
-- now standing: the mesh, or the ball itself before the upload.
function CloudMeshes.swap(ball: any, kind: string, width: number?, tint: boolean?): any
	local store = CloudMeshes.store()
	local mesh: any = RaceMeshes.ready(store and store:FindFirstChild(CloudMeshes.KINDS[kind]))
	if not mesh then
		return ball
	end
	local cloud = mesh:Clone()
	cloud.Size = mesh.Size * ((width or ball.Size.X) / mesh.Size.X)
	cloud.CFrame, cloud.Name, cloud.Color = ball.CFrame, ball.Name, ball.Color
	cloud.Anchored, cloud.Transparency, cloud.CastShadow = true, ball.Transparency, ball.CastShadow
	-- The mesh only shows: its Box collision would wall off empty corners round the puff.
	cloud.CanCollide, cloud.CanTouch, cloud.CanQuery = false, false, false
	if tint then
		cloud.TextureID = ""
	end
	for _, tag in ball:GetTags() do
		cloud:AddTag(tag)
	end
	cloud.Parent = ball.Parent
	if ball.CanCollide then -- a puff players stand on keeps its round ball as the collider,
		-- shrunk to the mesh's thinnest side so it never sticks out above the cloud
		local d = math.min(cloud.Size.X, cloud.Size.Y, cloud.Size.Z)
		ball.Size, ball.Transparency, ball.CastShadow = ball.Size * (d / ball.Size.X), 1, false
		for _, tag in ball:GetTags() do
			ball:RemoveTag(tag)
		end
	else
		ball:Destroy()
	end
	return cloud
end

return CloudMeshes
