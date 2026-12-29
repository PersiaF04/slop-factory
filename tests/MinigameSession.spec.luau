-- MinigameSession (#1756 C2): the shared contract: stars, the session attribute, reason lines.
local MinigameSession = require("../templates/simulator/src/shared/MinigameSession")
local GoMinigame = require("../templates/simulator/src/server/GoMinigame")
local Slots = require("../templates/simulator/src/shared/Slots")

local function fakePlayer()
	local attrs = {}
	return {
		GetAttribute = function(_, k)
			return attrs[k]
		end,
		SetAttribute = function(_, k, v)
			attrs[k] = v
		end,
	}
end

return function(t)
	t.test("stars climb with the spec's thresholds, none without a spec", function()
		local spec = { stars = { 100, 250, 500 } }
		t.expect(MinigameSession.stars(spec, 99) == 0, "under the first bar")
		t.expect(MinigameSession.stars(spec, 100) == 1, "on the first bar")
		t.expect(MinigameSession.stars(spec, 499) == 2, "two")
		t.expect(MinigameSession.stars(spec, 9999) == 3, "capped at three")
		t.expect(
			MinigameSession.stars(nil, 9999) == 0 and MinigameSession.stars({}, 5) == 0,
			"no spec"
		)
	end)

	t.test("the Minigame attribute marks who is in a session", function()
		local p = fakePlayer()
		t.expect(MinigameSession.active(p) == nil, "nobody to start")
		MinigameSession.enter(p, "race")
		t.expect(MinigameSession.active(p) == "race", "in the race")
		MinigameSession.leave(p, "race")
		t.expect(MinigameSession.active(p) == nil, "out again")
	end)

	-- A game that ends late (a raid, a piñata window) must not clear another game's mark.
	t.test("leave clears only its own game's mark", function()
		local p = fakePlayer()
		MinigameSession.enter(p, "race")
		MinigameSession.leave(p, "raid")
		t.expect(MinigameSession.active(p) == "race", "the raid's late end keeps the race")
		MinigameSession.leave(p, "race")
		t.expect(MinigameSession.active(p) == nil, "the race's own leave clears it")
	end)

	-- Every caller in the game passes its id (a bare leave(player) is the bug this fixes).
	t.test("every leave call names its game", function()
		local fs = require("@lune/fs")
		local function scan(dir: string)
			for _, name in fs.readDir(dir) do
				local path = `{dir}/{name}`
				if fs.isDir(path) then
					scan(path)
				elseif name:match("%.luau$") then
					local src = fs.readFile(path)
					for call in src:gmatch("[%w_]*[Ss]ession%.leave%(([^)]*)%)") do
						t.expect(
							call:find(",", 1, true) ~= nil,
							`{name}: leave({call}) names its game`
						)
					end
					for call in src:gmatch("S%.leave%(([^)]*)%)") do
						t.expect(
							call:find(",", 1, true) ~= nil,
							`{name}: S.leave({call}) names its game`
						)
					end
				end
			end
		end
		scan("templates/simulator/src")
	end)

	t.test("every GoReply reason has a short line; the window reads as a clock", function()
		for _, why in { "missing", "cooldown", "closed", "locked", "nopad", "nochar" } do
			local line = MinigameSession.TEXT[why]
			t.expect(type(line) == "string", `{why} has a line`)
			local words = select(2, string.gsub(line, "%S+", ""))
			t.expect(words <= 8, `{why}: {words} words`)
		end
		t.expect(GoMinigame.COOLDOWN > 0, "the cooldown the line speaks for")
		t.expect(MinigameSession.opensIn(192) == "Opens in 3:12", MinigameSession.opensIn(192))
		t.expect(MinigameSession.opensIn(3725) == "Opens in 1:02:05", MinigameSession.opensIn(3725))
		t.expect(MinigameSession.opensIn(nil) == "" and MinigameSession.opensIn(0) == "", "none")
	end)

	t.test("the session slots are front overlays", function()
		for _, name in { "mgReply", "mgResult", "mgTutor" } do
			local s = Slots[name]
			t.expect(s and s.overlay and s.group == "front", name)
		end
		local tutor = Slots.mgTutor
		t.expect(
			tutor.pos[1] - tutor.size[1] / 2 >= 0.25 and tutor.pos[1] + tutor.size[1] / 2 <= 0.75,
			"the tutor pill clears the thumb zones"
		)
	end)
end
