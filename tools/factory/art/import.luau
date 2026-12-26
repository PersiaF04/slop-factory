-- `factory art`: uploads each model in a game's art manifest as a Roblox Model through the
-- Open Cloud Assets API (assets/opencloud.luau) and writes the asset ids back into the spec's
-- top-level `art:` map (id -> asset id), which the generator copies into Config.luau.
-- Models that already have an id are not uploaded again.

local OpenCloud = require("../assets/opencloud")

local Import = {}

-- The Open Cloud upload function from the environment's keys, or nil (with the reason)
-- when they are missing: art uploads need a real key, so there is no offline mode.
function Import.uploader(
	env: { [string]: string? },
	request: (any) -> any
): (((any) -> number)?, string?)
	local creator = if env.ROBLOX_CREATOR_GROUP_ID
		then { groupId = env.ROBLOX_CREATOR_GROUP_ID }
		elseif env.ROBLOX_CREATOR_USER_ID then { userId = env.ROBLOX_CREATOR_USER_ID }
		else nil
	if not env.ROBLOX_OPEN_CLOUD_KEY or not creator then
		return nil,
			"set ROBLOX_OPEN_CLOUD_KEY and ROBLOX_CREATOR_USER_ID (or _GROUP_ID) to upload art"
	end
	return OpenCloud.new({
		apiKey = env.ROBLOX_OPEN_CLOUD_KEY,
		creator = creator :: any,
		request = request,
	}).upload
end

-- Uploads the models missing from `existing`; returns every id -> asset id.
--   readFile(file) returns an FBX file's bytes; upload(Upload) returns the new asset id.
function Import.run(
	slug: string,
	models: { any },
	existing: { [string]: number }?,
	readFile: (string) -> string,
	upload: (any) -> number
): { [string]: number }
	local ids = table.clone(existing or {})
	for _, model in models do
		if not ids[model.id] then
			ids[model.id] = upload({
				assetType = "Model",
				displayName = `{slug} {model.id}`,
				description = "Original model generated for slop-factory",
				fileName = model.file,
				contentType = "model/fbx",
				content = readFile(model.file),
			})
		end
	end
	return ids
end

-- The spec text with its `art:` block replaced (or appended), ids sorted for stable diffs.
function Import.writeBack(text: string, ids: { [string]: number }): string
	local keys = {}
	for id in ids do
		table.insert(keys, id)
	end
	table.sort(keys)
	local lines = { "art:" }
	for _, id in keys do
		local value = ids[id] :: any
		if type(value) == "table" then -- a nested map such as art.pets (#755), kept sorted
			table.insert(lines, `  {id}:`)
			local inner = {}
			for key, assetId in value do
				table.insert(inner, `    {key}: {string.format("%d", assetId)}`)
			end
			table.sort(inner)
			table.move(inner, 1, #inner, #lines + 1, lines)
		else
			table.insert(lines, `  {id}: {string.format("%d", value)}`)
		end
	end
	local kept = {}
	local inArt = false
	for line in string.gmatch(text, "([^\n]*)\n?") do
		if string.match(line, "^art:") then
			inArt = true
		elseif inArt and not string.match(line, "^%s") then
			inArt = false
		end
		if not inArt then
			table.insert(kept, line)
		end
	end
	while kept[#kept] == "" do
		table.remove(kept)
	end
	return table.concat(kept, "\n") .. "\n" .. table.concat(lines, "\n") .. "\n"
end

return Import
