--!strict
-- Reads the live config file for `tools/liveops` (#338): a missing or invalid file comes
-- back as one line naming the problem, never a JSON decode stack trace.
local fs = require("@lune/fs")
local serde = require("@lune/serde")

local Load = {}

function Load.json(path: string): (any, string?)
	if not fs.isFile(path) then
		return nil, `{path}: no such file`
	end
	local ok, config = pcall(serde.decode, "json", fs.readFile(path))
	if not ok then
		return nil, `{path}: not JSON ({config})`
	elseif type(config) ~= "table" then
		return nil, `{path}: not a JSON object`
	end
	return config, nil
end

return Load
