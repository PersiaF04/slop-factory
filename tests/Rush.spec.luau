-- Breeze Rush (#846): the timed earn-race rules and the spec's optional `event` block.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Rules = require("../templates/simulator/src/shared/Rules")
local Rush = require("../templates/simulator/src/server/Rush")
local Spec = require("../tools/factory/spec")

-- A spec body good enough to parse: kite-rush's own spec, maybe with an event block.
local function loadSpec(event: any?): (any, { string }?)
	local spec = serde.decode("yaml", fs.readFile("games/kite-rush/spec.yaml"))
	if event ~= nil then
		spec.event = event
	end
	return Spec.parse(serde.encode("yaml", spec), "simulator")
end

return function(t)
	t.test("the schedule runs the window, then waits for the next", function()
		local config = { train = { currency = "Breeze" }, event = { every = 1800, window = 300 } }
		local on, left = Rules.rush(config, 1800 * 4 + 10)
		t.expect(on and left == 290, "inside the window, counting down to its end")
		on, left = Rules.rush(config, 1800 * 4 + 300)
		t.expect(not on and left == 1500, "the window is shut at its edge")
		t.expect(Rules.rushBanner(config, 1800 * 4 + 10):find("Rush") ~= nil)
		t.expect(Rules.rushBanner(config, 1800 * 4 + 400):find("24 min") ~= nil)
	end)

	t.test("a Config without an event block keeps the defaults", function()
		local on = Rules.rush({ train = { currency = "Breeze" } }, 10)
		t.expect(on, "the default round opens in the first five minutes")
	end)

	t.test("the board orders by total, and a tie goes to whoever reached it first", function()
		local scores = {}
		Rules.rushEarned(scores, "ana", 10, 100)
		Rules.rushEarned(scores, "bob", 10, 200)
		Rules.rushEarned(scores, "cal", 30, 300)
		local board = Rules.rushBoard(scores)
		t.expect(board[1].player == "cal" and board[2].player == "ana" and board[3].player == "bob")
		t.expect(Rules.rushWinner(scores) == "cal")
		Rules.rushEarned(scores, "bob", 20, 400) -- bob ties cal at 30, but later
		t.expect(Rules.rushWinner(scores) == "cal", "cal reached 30 first")
		Rules.rushEarned(scores, "bob", 1, 500)
		t.expect(Rules.rushWinner(scores) == "bob")
		t.expect(Rules.rushWinner({}) == nil, "nobody scored, nobody wins")
	end)

	t.test("the winner's perk holds until its expiry, across a rejoin", function()
		local save = { rushPerk = { name = "Gale-Head Aura", expires = 1000 } }
		t.expect(Rules.rushPerk(save, 999).name == "Gale-Head Aura")
		t.expect(Rules.rushPerk(save, 1000) == nil, "expired at its boundary")
		t.expect(Rules.rushPerk({}, 0) == nil and Rules.rushPerk(nil, 0) == nil)
	end)

	t.test("the server tracks a round, crowns the winner and pushes state", function()
		local ana, bob = { Name = "ana" }, { Name = "bob" }
		local saves = { [ana] = {}, [bob] = {} }
		local sent, aura = {}, {}
		local rush = Rush.new(
			{
				train = { currency = "Breeze" },
				event = { every = 100, window = 50, perk = { name = "P", boost = 1, lasts = 60 } },
			},
			Rules,
			{
				save = function(p)
					return saves[p]
				end,
				players = function()
					return { ana, bob }
				end,
				publish = function(p, payload)
					sent[p] = payload
				end,
				aura = function(winner, expires)
					aura[winner] = expires
				end,
			}
		)
		rush.tick(0) -- into 0: the window opens
		rush.earned(ana, 10, 5)
		rush.earned(bob, 20, 10)
		rush.tick(60) -- window shut: bob wins and the state broadcasts
		t.expect(saves[bob].rushPerk.name == "P" and saves[bob].rushPerk.expires == 120)
		t.expect(sent[bob].won.name == "bob" and sent[bob].won.total == 20)
		t.expect(sent[ana].won.name == "bob" and sent[ana].mine.rank == 2)
		t.expect(sent[bob].perk.name == "P", "the crowned perk reaches its holder's payload")
		t.expect(aura[bob] == 120, "the aura marker lands with the perk expiry")
		rush.earned(ana, 5, 70) -- outside the window: ignored
		rush.tick(100)
		t.expect(sent[ana].board[1] == nil, "a fresh round starts empty")
	end)

	t.test("a winner who already left still announces, granting nothing", function()
		local ana = { Name = "ana" }
		local sent = {}
		local rush = Rush.new(
			{ train = { currency = "B" }, event = { every = 100, window = 50 } },
			Rules,
			{
				save = function()
					return nil
				end,
				players = function()
					return { ana }
				end,
				publish = function(_, payload)
					sent.last = payload
				end,
			}
		)
		rush.tick(0)
		rush.earned(ana, 10, 5)
		rush.tick(60)
		t.expect(sent.last.won.name == "ana" and sent.last.perk == nil)
	end)

	t.test("a spec without event gets the defaults; a bad one errors", function()
		local spec = loadSpec()
		local event = spec.event
		t.expect(event.every == 1800 and event.window == 300, "5-minute round every 30")
		local perk = event.perk
		t.expect(perk.name == "Gale-Head Aura" and perk.boost == 1 and perk.lasts == 600)
		local _, errors = loadSpec({ every = 100, window = 200 })
		t.expect(errors ~= nil and table.concat(errors, ";"):find("event.window") ~= nil)
	end)
end
