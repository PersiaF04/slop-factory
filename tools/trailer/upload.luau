-- lune run tools/trailer/upload <spec.yaml> <thumbs dir>: uploads rendered thumb-N.png files and
-- sets them as the live place's thumbnails. Needs ROBLOX_OPEN_CLOUD_KEY and
-- ROBLOX_CREATOR_USER_ID (or _GROUP_ID); the key only ever goes in a request header.
local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local serde = require("@lune/serde")
local task = require("@lune/task")
local OpenCloud = require("../factory/assets/opencloud")
local Previews = require("./previews")

local input, dir = process.args[1], process.args[2]
local env = process.env
local creator = if env.ROBLOX_CREATOR_GROUP_ID
	then { groupId = env.ROBLOX_CREATOR_GROUP_ID }
	elseif env.ROBLOX_CREATOR_USER_ID then { userId = env.ROBLOX_CREATOR_USER_ID }
	else nil
if not input or not dir or not env.ROBLOX_OPEN_CLOUD_KEY or not creator then
	print("usage: lune run tools/trailer/upload <spec.yaml> <thumbs dir>")
	print("needs ROBLOX_OPEN_CLOUD_KEY and ROBLOX_CREATOR_USER_ID (or _GROUP_ID)")
	process.exit(2)
end
local thumbs = {}
for _, name in fs.readDir(dir) do
	if string.match(name, "^thumb%-%d%.png$") then
		thumbs[name] = fs.readFile(`{dir}/{name}`)
	end
end
local client = OpenCloud.new({
	apiKey = env.ROBLOX_OPEN_CLOUD_KEY,
	creator = creator :: any,
	request = net.request,
	sleep = task.wait,
})
local ids = Previews.publish(serde.decode("yaml", fs.readFile(input)), thumbs, client)
print(`set {#ids} thumbnails: {table.concat(ids, ", ")}`)
