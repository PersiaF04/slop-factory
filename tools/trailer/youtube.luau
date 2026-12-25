--!strict
-- YouTube Data API client for posting Shorts: refresh-token OAuth, then a resumable upload.
-- Needs YOUTUBE_CLIENT_ID, YOUTUBE_CLIENT_SECRET and YOUTUBE_REFRESH_TOKEN (CI secrets, never in
-- the repo); without them `new` returns nil and callers stay in dry-run. Videos go up private
-- unless YOUTUBE_PRIVACY says otherwise, so the owner approves each one before it is public.
-- Tokens are only sent in requests, never logged or put in errors.
local serde = require("@lune/serde")

local TOKEN = "https://oauth2.googleapis.com/token"
local UPLOAD =
	"https://www.googleapis.com/upload/youtube/v3/videos?uploadType=resumable&part=snippet,status,paidProductPlacementDetails"

local YouTube = {}

local function encode(value: string): string
	return (
		string.gsub(value, "[^%w%-%._~]", function(c)
			return string.format("%%%02X", string.byte(c))
		end)
	)
end

local function check(response: any, what: string)
	if not response.ok then
		error(`YouTube {what} failed: {response.statusCode} {response.statusMessage}`, 0)
	end
end

-- The upload metadata for one manifest post (tools/trailer/export.luau).
function YouTube.metadata(post: any, privacy: string): any
	local tags = {}
	for _, tag in post.hashtags do
		table.insert(tags, (string.gsub(tag, "^#", "")))
	end
	return {
		snippet = { title = post.title, description = post.caption, tags = tags, categoryId = "20" },
		-- Synthetic voice-overs are disclosed; the clips are for a general audience, not "made for kids".
		status = {
			privacyStatus = privacy,
			selfDeclaredMadeForKids = false,
			containsSyntheticMedia = true,
		},
		-- A paid series (export.luau paidPartnership) declares its paid promotion.
		paidProductPlacementDetails = { hasPaidProductPlacement = post.paidPartnership == true },
	}
end

function YouTube.new(env: { [string]: string? }, request: (any) -> any): any
	local id, secret, refresh =
		env.YOUTUBE_CLIENT_ID, env.YOUTUBE_CLIENT_SECRET, env.YOUTUBE_REFRESH_TOKEN
	if not id or id == "" or not secret or secret == "" or not refresh or refresh == "" then
		return nil
	end
	local privacy = env.YOUTUBE_PRIVACY or "private"
	local self = {}

	local function token(): string
		local form = `grant_type=refresh_token&client_id={encode(id)}&client_secret={encode(secret)}`
			.. `&refresh_token={encode(refresh)}`
		local response = request({
			url = TOKEN,
			method = "POST",
			headers = { ["content-type"] = "application/x-www-form-urlencoded" },
			body = form,
		})
		check(response, "token refresh")
		return serde.decode("json", response.body).access_token
	end

	-- Uploads one video and returns its YouTube id.
	function self.upload(post: any, video: string): string
		local auth = `Bearer {token()}`
		local start = request({
			url = UPLOAD,
			method = "POST",
			headers = {
				authorization = auth,
				["content-type"] = "application/json; charset=UTF-8",
				["x-upload-content-type"] = "video/mp4",
			},
			body = serde.encode("json", YouTube.metadata(post, privacy)),
		})
		check(start, "upload start")
		local done = request({
			url = start.headers.location,
			method = "PUT",
			headers = { authorization = auth, ["content-type"] = "video/mp4" },
			body = video,
		})
		check(done, "upload")
		return serde.decode("json", done.body).id
	end

	return self
end

return YouTube
