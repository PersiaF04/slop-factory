local fs = require("@lune/fs")
local Assets = require("../tools/factory/assets")
local Spec = require("../tools/factory/spec")

local SPEC_PATH = "games/kite-rush/spec.yaml"

return function(t)
	local text = fs.readFile(SPEC_PATH)
	local spec = Spec.parse(text, "simulator")
	-- The game as if `factory assets` had never run: no ids yet.
	local fresh = table.clone(spec)
	fresh.assets = nil

	t.test("offline without keys: placeholder ids, no requests", function()
		local ids = Assets.make(fresh, {}, function()
			error("no network offline")
		end)
		t.expect(
			ids.icon == 0 and ids.thumbnail == 0 and ids.sfx.train == 0 and ids.sfx.rebirth == 0
		)
	end)

	t.test("online: uploads images and generated sounds and returns their ids", function()
		local uploads, nextId = {}, 100
		local function request(options)
			if string.find(options.url, "elevenlabs", 1, true) then
				return { ok = true, statusCode = 200, body = "mp3" }
			end
			nextId += 1
			table.insert(
				uploads,
				string.match(options.body, 'name="fileContent"; filename="([^"]+)"')
			)
			return {
				ok = true,
				statusCode = 200,
				body = `\{"path":"operations/o","done":true,"response":\{"assetId":"{nextId}"}}`,
			}
		end
		local env =
			{ ROBLOX_OPEN_CLOUD_KEY = "k", ROBLOX_CREATOR_USER_ID = "1", ELEVENLABS_API_KEY = "e" }
		local ids = Assets.make(fresh, env, request)
		t.expect(
			ids.icon == 101
				and ids.thumbnail == 102
				and ids.paperPanel == 103
				and ids.paperCloud == 104
				and ids.sfx.train == 105
				and ids.sfx.rebirth == 107
				and ids.sfx.rushTap == 108
				and ids.sfx.crinkle == 109
				and ids.sfx.wurmRoar == 110 -- kite-rush runs the Mega-Wurm event (#1164)
		)
		t.expect(
			table.concat(uploads, ",")
				== "icon.png,thumbnail.png,paperPanel.png,paperCloud.png,train.mp3,hatch.mp3,rebirth.mp3,rushTap.mp3,crinkle.mp3,wurmRoar.mp3"
		)
	end)

	t.test("keeps ids the spec has and uploads only the missing ones", function()
		-- Kite Rush as if only its hand-made SFX had ids: no images, no planned SFX yet.
		local partial = table.clone(spec)
		partial.assets = { sfx = table.clone(spec.assets.sfx) }
		for _, key in { "train", "rushTap", "crinkle", "wurmRoar" } do
			partial.assets.sfx[key] = nil
		end
		local uploads = {}
		local function request(options)
			table.insert(
				uploads,
				string.match(options.body, 'name="fileContent"; filename="([^"]+)"')
			)
			return {
				ok = true,
				statusCode = 200,
				body = `\{"path":"operations/o","done":true,"response":\{"assetId":"{#uploads}"}}`,
			}
		end
		-- No ElevenLabs key: sounds the spec lacks stay 0, and the ones it has keep their ids.
		local ids = Assets.make(
			partial,
			{ ROBLOX_OPEN_CLOUD_KEY = "k", ROBLOX_CREATOR_USER_ID = "1" },
			request
		)
		t.expect(
			table.concat(uploads, ",") == "icon.png,thumbnail.png,paperPanel.png,paperCloud.png",
			table.concat(uploads, ",")
		)
		t.expect(ids.icon == 1 and ids.paperCloud == 4 and ids.sfx.train == 0)
		t.expect(
			ids.sfx.hatch == spec.assets.sfx.hatch and ids.sfx.bassBoom == spec.assets.sfx.bassBoom
		)
		local again = Assets.make(Spec.parse(Assets.writeBack(text, ids), "simulator"), {}, request)
		t.expect(#uploads == 4 and again.paperCloud == 4 and again.sfx.bassBoom == ids.sfx.bassBoom)
	end)

	t.test("committed store art wins over a drawing; scenes wait for theirs (#1568)", function()
		local sent = {}
		local function request(options)
			local name = string.match(options.body, 'name="fileContent"; filename="([^"]+)"')
			sent[name] = string.match(options.body, "\r\n\r\n(ART:%w+)\r\n")
			return {
				ok = true,
				statusCode = 200,
				body = `\{"path":"operations/o","done":true,"response":\{"assetId":"5"}}`,
			}
		end
		local env = { ROBLOX_OPEN_CLOUD_KEY = "k", ROBLOX_CREATOR_USER_ID = "1" }
		local ids = Assets.make(fresh, env, request, function(key)
			return if key == "icon" or key == "thumbnailHatch" then `ART:{key}` else nil
		end)
		t.expect(
			sent["icon.png"] == "ART:icon" and sent["thumbnailHatch.png"] == "ART:thumbnailHatch"
		)
		t.expect(sent["thumbnail.png"] == nil and sent["paperCloud.png"] == nil, "drawn, not art")
		t.expect(
			ids.thumbnailHatch == 5 and ids.thumbnailWurm == nil and not sent["thumbnailWurm.png"]
		)
		t.expect(Spec.parse(Assets.writeBack(text, ids), "simulator") ~= nil, "schema has the keys")
	end)

	t.test("write-back appends once, replaces on rerun and keeps the spec valid", function()
		local ids = { icon = 7, thumbnail = 8, paperPanel = 11, sfx = { train = 9, hatch = 10 } }
		local once = Assets.writeBack(text, ids)
		local twice = Assets.writeBack(once, ids)
		t.expect(
			once == twice
				and string.find(
					once,
					"\nassets:\n  icon: 7\n  paperPanel: 11\n  thumbnail: 8\n  sfx:\n    hatch: 10\n",
					1,
					true
				)
		)
		local parsed, errors = Spec.parse(once, "simulator")
		t.expect(parsed ~= nil and parsed.assets.sfx.train == 9, table.concat(errors, "\n"))
	end)
end
