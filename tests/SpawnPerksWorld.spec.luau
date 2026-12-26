-- Spawn perks in the world (#888): the orb and potion stand stand at the spawn pad, and their
-- touch and prompt run the Rules (cooldown, free pour, paid refill).
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Economy = require("../packages/framework/src/Economy")
local Rules = require("../templates/simulator/src/shared/Rules")
local SpawnPerks = require("../templates/simulator/src/server/SpawnPerks")

local config = luau.load(fs.readFile("games/kite-rush/Config.luau"))()

-- A stand-in signal: Connect keeps the handler, fire runs it.
local function signal(): any
	local s = {}
	function s:Connect(fn)
		s.fn = fn
	end
	return s
end

return function(t)
	t.test("the orb floats over the spawn pad and the potion stand has a prompt", function()
		local spawn = roblox.CFrame.new(10, 5, 10)
		local built = SpawnPerks.build(config, Rules, roblox, roblox.Instance.new("Folder"), spawn)
		t.expect(built.orb.Name == "BreezeOrb" and built.orb.Material == roblox.Enum.Material.Neon)
		t.expect((built.orb.CFrame.Position - spawn.Position).Magnitude < 15, "beside the pad")
		t.expect(built.orb.CFrame.Position.Y > spawn.Position.Y, "floating")
		t.expect(built.prompt.Parent == built.stand, "the stand's prompt")
		t.expect(built.prompt.ObjectText == "2x Luck Potion (first free, then 5 Gems)", "the price")
	end)

	t.test("a touch takes the orb once per cooldown; the prompt pours then refills", function()
		local orb, prompt = { Touched = signal() }, { Triggered = signal() }
		local player = {}
		local data = { currencies = { Breeze = 0, Gems = 5, Static = 0 } }
		local now, taken = 100, {}
		SpawnPerks.wire(config, Rules, { orb = orb, prompt = prompt }, {
			rbx = roblox,
			data = function()
				return data
			end,
			economy = Economy.new(config.currencies),
			player = function(hit)
				return if hit == "foot" then player else nil
			end,
			now = function()
				return now
			end,
			taken = function(_, kind)
				table.insert(taken, kind)
			end,
		})
		orb.Touched.fn("foot")
		orb.Touched.fn("foot")
		orb.Touched.fn("rock")
		t.expect(#taken == 1 and Rules.boostLeft(data, "breeze", now) == 300, "one orb")
		prompt.Triggered.fn(player)
		prompt.Triggered.fn(player)
		prompt.Triggered.fn(player)
		t.expect(#taken == 3 and data.currencies.Gems == 0, "free pour, one 5-Gem refill")
		t.expect(Rules.boostLeft(data, "luck", now) == 600, "ten minutes of 2x Luck")
	end)
end
