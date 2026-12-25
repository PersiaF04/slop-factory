local fs = require("@lune/fs")
local Config = require("../templates/fighter/src/shared/Config")
local Duel = require("../templates/fighter/src/shared/Duel")

local function fighter(power: number)
	return { stats = { power = power, speed = 0, spirit = 0 } }
end

return function(t)
	t.test("a duel needs an accepted, fresh invite between two free players", function()
		local state = Duel.new()
		t.expect(not Duel.challenge(state, "a", "a", 0), "not yourself")
		t.expect(Duel.challenge(state, "a", "b", 0))
		t.expect(Duel.accept(Config, state, "b", Config.duel.inviteSeconds + 1) == nil, "stale")
		Duel.challenge(state, "a", "b", 100)
		local fight = Duel.accept(Config, state, "b", 101)
		t.expect(fight and fight.health.a == Config.duel.health and state.fights.a == fight)
		t.expect(Duel.accept(Config, state, "b", 102) == nil, "an invite is used once")
		local _, reason = Duel.challenge(state, "c", "a", 102)
		t.expect(reason == "already dueling")
	end)

	t.test("hits use unlocked techniques at base damage, paced by the attack cooldown", function()
		local state, a, b = Duel.new(), fighter(30), fighter(0)
		Duel.challenge(state, "a", "b", 0)
		Duel.accept(Config, state, "b", 1)
		t.expect(Duel.hit(Config, state, "b", b, "crash_spoon", 2) == 0, "locked for b")
		t.expect(Duel.hit(Config, state, "a", a, "crash_spoon", 2) == 10)
		t.expect(Duel.hit(Config, state, "a", a, "crash_spoon", 2.1) == 0, "too fast")
		a.transform = { tier = "toast_glow", startedAt = 2 } -- a transformation never applies
		t.expect(Duel.hit(Config, state, "a", a, "crash_spoon", 3) == 10)
		t.expect(state.fights.a.health.b == Config.duel.health - 20)
	end)

	t.test("the last hit ends the duel and names the winner; leaving forfeits", function()
		local state, a = Duel.new(), fighter(400)
		Duel.challenge(state, "a", "b", 0)
		Duel.accept(Config, state, "b", 0)
		local hits, winner, loser = 0, nil, nil
		for i = 1, 100 do
			local _
			_, winner, loser = Duel.hit(Config, state, "a", a, "sizzle_comet", i)
			hits += 1
			if winner then
				break
			end
		end
		t.expect(winner == "a" and loser == "b" and hits == math.ceil(Config.duel.health / 75))
		t.expect(state.fights.a == nil and state.fights.b == nil)
		Duel.challenge(state, "a", "b", 200)
		Duel.accept(Config, state, "b", 200)
		t.expect(Duel.leave(state, "b") == "a" and state.fights.a == nil)
		t.expect(Duel.leave(state, "b") == nil)
	end)

	t.test("property: wins pay at most dailyWins rewards a day", function()
		local data, paid = {}, 0
		for _ = 1, 50 do
			paid += Duel.reward(Config, data, 20000)
		end
		t.expect(paid == Config.duel.reward * Config.duel.dailyWins, tostring(paid))
		t.expect(Duel.reward(Config, data, 20001) == Config.duel.reward, "a new day pays again")
	end)
	t.test("the server routes hits to a duel, pays capped wins and forfeits on leave", function()
		local server = fs.readFile("templates/fighter/src/server/init.server.luau")
		t.expect(
			string.find(server, 'guarded("Duel", {}, 2,', 1, true),
			"the intent names no target"
		)
		t.expect(string.find(server, "if duels.fights[player] then\n\t\tduelHit(", 1, true))
		t.expect(string.find(server, "Duel.reward(Config, owner, os.time() // 86400)", 1, true))
		t.expect(string.find(server, "Duel.leave(duels, player)", 1, true))
	end)
end
