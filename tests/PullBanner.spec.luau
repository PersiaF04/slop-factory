-- PullBanner (#1186): the rare-pull banner's queue — one at a time, rarer first, bursts fold.
local PullBanner = require("../templates/simulator/src/shared/PullBanner")
local RewardFx = require("../packages/framework/src/RewardFx")
local Rules = require("../templates/simulator/src/shared/Rules")
local Config = require("../games/kite-rush/Config")

local RARITIES =
	{ { name = "Common" }, { name = "Rare" }, { name = "Legendary" }, { name = "Mythic" } }
local function pull(player: string, item: string, rarity: string): any
	return { player = player, item = item, rarity = rarity, id = item }
end

return function(t)
	t.test("only toast-worthy, well-formed pulls are queued", function()
		local q = PullBanner.new()
		t.expect(
			not PullBanner.push(q, RARITIES, pull("Ava", "Puff", "Common")),
			"a Common is quiet"
		)
		t.expect(not PullBanner.push(q, RARITIES, pull("Ava", "Puff", "Shiny")), "unknown rarity")
		t.expect(not PullBanner.push(q, RARITIES, { player = 5, item = "Puff", rarity = "Rare" }))
		t.expect(not PullBanner.push(q, RARITIES, "Rare"), "not a table")
		t.expect(PullBanner.push(q, RARITIES, pull(string.rep("é", 99), "Moth", "Rare")))
		local banner = PullBanner.take(q) :: any
		t.expect(utf8.len(banner.player) == PullBanner.MAX_NAME and banner.id == "Moth", "clipped")
		t.expect(PullBanner.take(q) == nil, "one banner, then none")
	end)

	t.test("rarer pulls jump ahead; equal ranks keep arrival order", function()
		local q = PullBanner.new()
		PullBanner.push(q, RARITIES, pull("A", "Moth", "Rare"))
		PullBanner.push(q, RARITIES, pull("B", "Moth", "Rare"))
		PullBanner.push(q, RARITIES, pull("C", "Drake", "Mythic"))
		local order = {}
		for _ = 1, 3 do
			table.insert(order, (PullBanner.take(q) :: any).player)
		end
		t.expect(table.concat(order) == "CAB", table.concat(order))
	end)

	t.test("a burst of the same pull folds into one banner with a count", function()
		local q = PullBanner.new()
		for _ = 1, 3 do
			PullBanner.push(q, RARITIES, pull("Ava", "Gale Moth", "Legendary"))
		end
		PullBanner.push(q, RARITIES, pull("Bo", "Gale Moth", "Legendary"))
		local banner = PullBanner.take(q) :: any
		local who, what = PullBanner.lines(banner)
		t.expect(who == "Ava pulled" and what == "Legendary Gale Moth x3", what)
		t.expect(select(2, PullBanner.lines(PullBanner.take(q) :: any)) == "Legendary Gale Moth")
	end)

	t.test("a full queue drops the commonest, never a rarer pull", function()
		local q = PullBanner.new()
		for i = 1, PullBanner.MAX_QUEUE do
			PullBanner.push(q, RARITIES, pull(`R{i}`, "Moth", "Rare"))
		end
		t.expect(not PullBanner.push(q, RARITIES, pull("R9", "Moth", "Rare")), "no room for a Rare")
		t.expect(PullBanner.push(q, RARITIES, pull("M", "Drake", "Mythic")), "a Mythic makes room")
		t.expect(#q.waiting == PullBanner.MAX_QUEUE, "still capped")
		t.expect((PullBanner.take(q) :: any).player == "M", "and shows first")
		local last = q.waiting[#q.waiting]
		t.expect(last.player == "R2", `the newest Rare went: {last.player}`)
	end)

	t.test("rarer banners hold longer, capped; only the rarest tier is loud", function()
		local rare, legendary =
			PullBanner.hold(RARITIES, "Rare"), PullBanner.hold(RARITIES, "Legendary")
		t.expect(rare == PullBanner.HOLD.base and legendary > rare, "longer the rarer")
		t.expect(PullBanner.hold(RARITIES, "Mythic") <= PullBanner.HOLD.max, "capped")
		t.expect(PullBanner.loud(RARITIES, "Mythic") and not PullBanner.loud(RARITIES, "Legendary"))
	end)

	t.test("the server throttles each player's Rare toasts, never a rarer one", function()
		local last, gap = {}, PullBanner.HOLD.base
		t.expect(PullBanner.allow(last, "ava", 2, 10) and not PullBanner.allow(last, "ava", 2, 11))
		t.expect(PullBanner.allow(last, "bo", 2, 11), "per player")
		t.expect(PullBanner.allow(last, "ava", 3, 11) and PullBanner.allow(last, "ava", 4, 11))
		t.expect(PullBanner.allow(last, "ava", 2, 10 + gap), "open again after the gap")
	end)

	t.test("the server's hatch toast carries the critter id and queues as a banner", function()
		local fired = {}
		local remote = {
			FireAllClients = function(_, event)
				table.insert(fired, event)
			end,
		}
		local rarities = Config.collection.rarities
		local toast = Rules.hatchToast(Config, "Ava", "gale_moth")
		t.expect(RewardFx.toast(remote, rarities, toast) and fired[1].id == "gale_moth")
		local q = PullBanner.new()
		t.expect(
			PullBanner.push(q, rarities, fired[1]) and (PullBanner.take(q) :: any).id == "gale_moth"
		)
	end)
end
