local Export = require("../tools/trailer/export")
local Spec = require("../tools/factory/spec")
local YouTube = require("../tools/trailer/youtube")
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

local SECRETS = {
	YOUTUBE_CLIENT_ID = "cid",
	YOUTUBE_CLIENT_SECRET = "s/ecret",
	YOUTUBE_REFRESH_TOKEN = "1//refresh",
}

return function(t)
	local spec = assert(Spec.parse(fs.readFile("games/kite-rush/spec.yaml"), "simulator"))
	local post = Export.manifests(spec).shorts[1]

	t.test("dry run without every secret: no client, no requests", function()
		t.expect(YouTube.new({}, error) == nil)
		t.expect(
			YouTube.new({ YOUTUBE_CLIENT_ID = "cid", YOUTUBE_CLIENT_SECRET = "x" }, error) == nil
		)
	end)

	t.test("uploads private, disclosed, gaming Shorts through a resumable upload", function()
		local sent = {}
		local client = YouTube.new(SECRETS, function(request)
			table.insert(sent, request)
			if #sent == 1 then
				return { ok = true, statusCode = 200, body = '{"access_token":"ya29.token"}' }
			elseif #sent == 2 then
				return {
					ok = true,
					statusCode = 200,
					headers = { location = "https://upload/session" },
					body = "",
				}
			end
			return { ok = true, statusCode = 201, body = '{"id":"abc123"}' }
		end)
		t.expect(client.upload(post, "mp4-bytes") == "abc123")
		t.expect(string.find(sent[1].body, "refresh_token=1%2F%2Frefresh", 1, true), sent[1].body)
		t.expect(string.find(sent[1].body, "client_secret=s%2Fecret", 1, true))
		local meta = serde.decode("json", sent[2].body)
		t.expect(sent[2].headers.authorization == "Bearer ya29.token")
		t.expect(
			meta.status.privacyStatus == "private" and meta.status.containsSyntheticMedia == true
		)
		t.expect(meta.snippet.categoryId == "20" and meta.snippet.title == post.title)
		t.expect(
			table.find(meta.snippet.tags, "kiterush") and table.find(meta.snippet.tags, "shorts")
		)
		t.expect(
			sent[3].url == "https://upload/session"
				and sent[3].method == "PUT"
				and sent[3].body == "mp4-bytes"
		)
	end)

	t.test("failures name the step, never the tokens", function()
		local client = YouTube.new(SECRETS, function()
			return { ok = false, statusCode = 401, statusMessage = "Unauthorized" }
		end)
		local ok, err = pcall(client.upload, post, "x")
		t.expect(not ok and string.find(err, "token refresh failed: 401", 1, true))
		t.expect(
			not string.find(err, "refresh_token", 1, true)
				and not string.find(err, "s/ecret", 1, true)
		)
	end)

	t.test("the post CLI only lists what it would post without the secrets", function()
		local dir = "build/test-post"
		fs.writeDir(dir)
		fs.writeFile(`{dir}/{post.file}`, "not really a video")
		local result = process.spawn(
			"lune",
			{ "run", "tools/trailer/post", "games/kite-rush/spec.yaml", dir },
			{ env = { YOUTUBE_CLIENT_ID = "" } }
		)
		fs.removeDir(dir)
		t.expect(result.ok, result.stdout .. result.stderr)
		t.expect(
			result.stdout == `dry run: would post {post.file} as "{post.title}"\n`,
			result.stdout
		)
	end)

	t.test("an empty videos folder says so and fails", function()
		local dir = "build/test-post-empty"
		fs.writeDir(dir)
		local result = process.spawn(
			"lune",
			{ "run", "tools/trailer/post", "games/kite-rush/spec.yaml", dir },
			{ env = { YOUTUBE_CLIENT_ID = "" } }
		)
		fs.removeDir(dir)
		t.expect(not result.ok and result.code == 1, tostring(result.code))
		t.expect(result.stdout == `no rendered videos in {dir}\n`, result.stdout)
	end)

	t.test("a paid post declares paid promotion on upload; an organic one does not", function()
		local manual = { title = "t", caption = "c", hashtags = { "#ad", "#roblox" } }
		local organic = YouTube.metadata(manual, "private")
		t.expect(organic.paidProductPlacementDetails.hasPaidProductPlacement == false)
		manual.paidPartnership = true
		local paid = YouTube.metadata(manual, "private")
		t.expect(paid.paidProductPlacementDetails.hasPaidProductPlacement == true)
	end)
end
