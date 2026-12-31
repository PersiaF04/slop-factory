-- Roblox Open Cloud Assets API client: multipart upload, then poll the operation until the
-- asset id is ready. `request` is @lune/net's net.request (injected so tests replay a
-- recorded fixture). The API key is only ever sent as a header, never logged.
local serde = require("@lune/serde")

local BASE = "https://apis.roblox.com/assets/v1/"
local BOUNDARY = "slop-factory-boundary-7f3a"

export type Options = {
	apiKey: string,
	creator: { userId: string | number } | { groupId: string | number },
	request: (options: any) -> any,
	sleep: ((seconds: number) -> ())?,
	maxPolls: number?,
}
export type Upload = {
	assetType: string, -- "Decal" for images, "Audio" for sounds
	displayName: string,
	description: string,
	fileName: string,
	contentType: string, -- e.g. "image/png", "audio/mpeg"
	content: string,
}

local OpenCloud = {}

-- The `request` metadata goes as a plain form field, as `curl --form 'request={...}'` sends it:
-- no filename and no Content-Type. With a filename Roblox reads it as a file and answers
-- 400 "Request body cannot be empty." (Upload assets run 52913474017, #1568).
function OpenCloud.requestField(meta: string): string
	return `--{BOUNDARY}\r\nContent-Disposition: form-data; name="request"\r\n\r\n{meta}\r\n`
end

function OpenCloud.multipart(upload: Upload, creator: any): string
	local meta = serde.encode("json", {
		assetType = upload.assetType,
		displayName = upload.displayName,
		description = upload.description,
		creationContext = { creator = creator },
	})
	return table.concat({
		OpenCloud.requestField(meta),
		`--{BOUNDARY}\r\nContent-Disposition: form-data; name="fileContent"; filename="{upload.fileName}"\r\n`,
		`Content-Type: {upload.contentType}\r\n\r\n{upload.content}\r\n--{BOUNDARY}--\r\n`,
	})
end

function OpenCloud.new(options: Options)
	local self = {}

	local function call(method: string, path: string, body: string?, contentType: string?): any
		local response = options.request({
			url = BASE .. path,
			method = method,
			headers = { ["x-api-key"] = options.apiKey, ["content-type"] = contentType },
			body = body,
		})
		if not response.ok then
			-- Roblox's error body names the reason (a bad field, a missing scope); never the key.
			local reason = string.sub(tostring(response.body or ""), 1, 300)
			if string.find(reason, options.apiKey, 1, true) then
				reason = "(body withheld)"
			end
			error(
				`Open Cloud {method} {path} failed: {response.statusCode} {response.statusMessage} {reason}`,
				0
			)
		end
		return serde.decode("json", response.body)
	end

	-- Polls a long-running operation until it is done and returns its response.
	local function finish(operation: any): any
		for _ = 1, options.maxPolls or 10 do
			if operation.done then
				return operation.response
					or error(`Open Cloud operation {operation.path} finished empty`, 0)
			end
			if options.sleep then
				options.sleep(1)
			end
			operation = call("GET", operation.path)
		end
		error(`Open Cloud operation {operation.path} did not finish`, 0)
	end

	-- Uploads and returns the new asset id (a number).
	function self.upload(upload: Upload): number
		local body = OpenCloud.multipart(upload, options.creator)
		local operation = call("POST", "assets", body, `multipart/form-data; boundary={BOUNDARY}`)
		local response = finish(operation)
		return tonumber(response.assetId)
			or error(`Open Cloud operation {operation.path} finished without an asset id`, 0)
	end

	-- Replaces a place's detail-page thumbnails (its "previews") with `imageIds`, in order.
	function self.setPreviews(placeId: number, imageIds: { number }, altText: string)
		local previews = {}
		for _, id in imageIds do
			table.insert(previews, { asset = `assets/{id}`, altText = altText })
		end
		local meta = serde.encode("json", { assetId = placeId, previews = previews })
		local body = OpenCloud.requestField(meta) .. `--{BOUNDARY}--\r\n`
		local path = `assets/{placeId}?updateMask=previews`
		local reply = call("PATCH", path, body, `multipart/form-data; boundary={BOUNDARY}`)
		if string.match(reply.path or "", "^operations/") then
			finish(reply) -- a long-running update; otherwise the reply is the updated asset
		end
	end

	return self
end

return OpenCloud
