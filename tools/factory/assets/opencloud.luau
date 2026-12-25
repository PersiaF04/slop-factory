-- Roblox Open Cloud Assets API client: multipart upload, then poll the operation until the
-- asset id is ready. `request` is @lune/net's net.request (injected so tests replay a
-- recorded fixture). The API key is only ever sent as a header, never logged.
local serde = require("@lune/serde")

local BASE = "https://apis.roblox.com/assets/v1/"
local BOUNDARY = "slop-factory-boundary-7f3a"

export type Options = {
	apiKey: string,
	creator: { userId: string } | { groupId: string },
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

function OpenCloud.multipart(upload: Upload, creator: any): string
	local meta = serde.encode("json", {
		assetType = upload.assetType,
		displayName = upload.displayName,
		description = upload.description,
		creationContext = { creator = creator },
	})
	return table.concat({
		`--{BOUNDARY}\r\nContent-Disposition: form-data; name="request"\r\n\r\n{meta}\r\n`,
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
			error(
				`Open Cloud {method} {path} failed: {response.statusCode} {response.statusMessage}`,
				0
			)
		end
		return serde.decode("json", response.body)
	end

	-- Uploads and returns the new asset id (a number).
	function self.upload(upload: Upload): number
		local body = OpenCloud.multipart(upload, options.creator)
		local operation = call("POST", "assets", body, `multipart/form-data; boundary={BOUNDARY}`)
		for _ = 1, options.maxPolls or 10 do
			if operation.done then
				local id = operation.response and tonumber(operation.response.assetId)
				return id
					or error(
						`Open Cloud operation {operation.path} finished without an asset id`,
						0
					)
			end
			if options.sleep then
				options.sleep(1)
			end
			operation = call("GET", operation.path)
		end
		error(`Open Cloud operation {operation.path} did not finish`, 0)
	end

	return self
end

return OpenCloud
