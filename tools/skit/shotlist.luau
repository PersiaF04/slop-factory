--!strict
-- Skit shot lists (#982): games/<slug>/skits/<id>.yaml -> a validated list of shots the
-- voice and viseme passes (parts 2-3) turn into timed tracks, and the Studio runner plays.
local fs = require("@lune/fs")
local serde = require("@lune/serde")

local Schema = require("../factory/schema")

local SCHEMA = serde.decode("json", fs.readFile("tools/skit/shotlist.schema.json"))

local Shotlist = {}

-- Schema errors plus the cross-field checks a schema can't say: actor ids unique, and
-- every shot names an actor that exists.
function Shotlist.validate(skit: any): { string }
	local errors = Schema.validate(SCHEMA, skit)
	if #errors > 0 or type(skit) ~= "table" then
		return errors
	end
	local known = {}
	for i, actor in skit.actors do
		if known[actor.id] then
			table.insert(errors, `actors[{i}].id: duplicate {actor.id}`)
		end
		known[actor.id] = true
	end
	for i, shot in skit.shots do
		if not known[shot.actor] then
			table.insert(errors, `shots[{i}].actor: unknown actor {shot.actor}`)
		end
	end
	table.sort(errors)
	return errors
end

-- The decoded shot list, or nil plus the errors when the file fails.
function Shotlist.load(path: string): (any?, { string })
	if not fs.isFile(path) then
		return nil, { `{path}: no such file` }
	end
	local ok, skit = pcall(serde.decode, "yaml", fs.readFile(path))
	if not ok then
		return nil, { `{path}: not valid yaml` }
	end
	local errors = Shotlist.validate(skit)
	if #errors > 0 then
		return nil, errors
	end
	return skit, {}
end

return Shotlist
