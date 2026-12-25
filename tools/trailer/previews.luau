--!strict
-- Uploads a game's rendered thumbnails (thumb-1.png ... from `npm run still`) as images and sets
-- them, in order, as the live place's detail-page thumbnails. Never runs without a publish block.
local Previews = {}

export type Client = {
	upload: (any) -> number,
	setPreviews: (placeId: number, imageIds: { number }, altText: string) -> (),
}

-- `thumbs` maps file name to PNG bytes. Returns the uploaded image ids in thumbnail order.
function Previews.publish(spec: any, thumbs: { [string]: string }, client: Client): { number }
	local placeId = spec.publish and spec.publish.livePlaceId
	if not placeId then
		error(`{spec.slug}: no publish.livePlaceId to set thumbnails on`, 0)
	end
	local ids = {}
	for i = 1, 5 do
		local file = `thumb-{i}.png`
		local content = thumbs[file]
		if not content then
			break
		end
		table.insert(
			ids,
			client.upload({
				assetType = "Decal",
				displayName = `{spec.name} thumbnail {i}`,
				description = `Gameplay thumbnail for {spec.name}`,
				fileName = file,
				contentType = "image/png",
				content = content,
			})
		)
	end
	if #ids < 3 then
		error(`{spec.slug}: found {#ids} rendered thumbnails, need 3-5`, 0)
	end
	client.setPreviews(placeId, ids, `Gameplay from {spec.name}`)
	return ids
end

return Previews
