-- Storm Piñata (#888): the server-owned click count, one burst per window, reset on flip.
local Rules = require("../templates/simulator/src/shared/Rules")
local Pinata = require("../templates/simulator/src/server/Pinata")

local function make(hits: number?, baseline: number?, online: { any }?)
	local bursts, sent, attr, left, clock, results = {}, {}, {}, {}, { n = 0 }, {}
	-- results: player -> { score, won } from the record/send card deps (#1756 bug 5)
	local pinata = Pinata.new(
		{
			minigames = {
				pinata = {
					every = 100,
					window = 50,
					hits = hits or 3,
					orbs = 4,
					players = baseline or 1,
					pot = 60,
				},
			},
		},
		Rules,
		{
			players = function()
				return online or { { Name = "ana" } }
			end,
			burst = function(orbs)
				table.insert(bursts, orbs)
			end,
			publish = function(_, state)
				sent.last = state
			end,
			clock = function(opensAt, endsAt)
				clock.n += 1
				clock.at, clock.ends = opensAt, endsAt
			end,
			session = { -- shared/MinigameSession's shape, recorded per player
				enter = function(player, id)
					attr[player] = id
				end,
				leave = function(player, id)
					attr[player] = nil
					left[player] = id -- the guarded leave takes the game's id (#1939)
				end,
			},
			record = function(_, score)
				return { id = "pinata", score = score }
			end,
			send = function(player, result)
				results[player] = result
			end,
		}
	)
	return pinata, bursts, sent, attr, left, results, clock
end

return function(t)
	t.test("clicks only count inside the window and a full bar bursts once", function()
		local pinata, bursts = make()
		local ana = { Name = "ana" }
		t.expect(not pinata.click(ana, 60), "outside the window the click does nothing")
		t.expect(pinata.click(ana, 10) and pinata.click(ana, 11))
		t.expect(#bursts == 0, "two of three clicks: still holding")
		pinata.click(ana, 12)
		t.expect(#bursts == 1 and bursts[1] == 4, "the third click bursts into 4 orbs")
		t.expect(not pinata.click(ana, 13), "a spent round takes no more")
		t.expect(#bursts == 1, "still one burst")
	end)

	t.test("the next window reopens with a fresh count", function()
		local pinata, bursts, sent = make(1)
		local ana = { Name = "ana" }
		pinata.click(ana, 10)
		t.expect(#bursts == 1)
		pinata.tick(210) -- the clock flipped into the next window while idle
		t.expect(sent.last.hits == 0 and sent.last.on, "the reset publishes a fresh count")
		t.expect(pinata.click(ana, 220) and #bursts == 2, "a new window bursts again")
	end)

	t.test("a window nobody clicks still resets on the tick", function()
		local pinata, _, sent = make()
		pinata.click({ Name = "ana" }, 10)
		pinata.tick(160) -- past the window, mid-idle
		t.expect(sent.last.hits == 0 and not sent.last.on, "stale hits cleared on the flip")
		t.expect(sent.last.nextIn == 40, "the countdown points at the next window")
	end)
	t.test("the bursting click says so and the round's hitters are listed once each", function()
		local pinata = make(3)
		local ana, bo = { Name = "ana" }, { Name = "bo" }
		local hit, burst = pinata.click(ana, 10)
		t.expect(hit and not burst, "a plain hit")
		pinata.click(ana, 11)
		hit, burst = pinata.click(bo, 12)
		t.expect(hit and burst, "the third click bursts")
		local who = pinata.hitters()
		t.expect(#who == 2 and who[1] == ana and who[2] == bo, "ana then bo, once each")
		t.expect(select(2, pinata.click(bo, 13)) == false, "a spent round: no second burst")
		pinata.tick(210)
		t.expect(#pinata.hitters() == 0, "a new window starts with nobody")
	end)

	t.test("a click marks the session for the round and the flip clears every hitter", function()
		local pinata, _, _, attr = make()
		local ana, bo = { Name = "ana" }, { Name = "bo" }
		pinata.click(ana, 10)
		t.expect(attr[ana] == "pinata", "the first click marks the hitter")
		pinata.click(bo, 11)
		t.expect(attr[bo] == "pinata", "each hitter marks once")
		pinata.tick(110) -- the clock flipped: the round's over for everyone in it
		t.expect(not attr[ana] and not attr[bo], "the flip unmarks the round's hitters")
		pinata.click(ana, 115)
		t.expect(attr[ana] == "pinata" and not attr[bo], "the next round marks fresh")
	end)

	-- #1920's check: marks used to live until the next 600 s period — they drop on the
	-- burst itself, and on the first tick after the window shuts without one.
	t.test("the burst drops the marks at once; an unspent window clears on its off-tick", function()
		local pinata, _, _, attr, left = make(3)
		local ana, bo = { Name = "ana" }, { Name = "bo" }
		pinata.click(ana, 10)
		pinata.click(bo, 11)
		pinata.click(ana, 12) -- the third hit bursts it
		t.expect(
			not attr[ana] and not attr[bo] and left[ana] == "pinata",
			"the burst unmarks inside the window, pinata's own leave"
		)
		pinata.tick(110) -- the next period's window is open
		pinata.click(ana, 115)
		t.expect(attr[ana] == "pinata", "a new round marks fresh")
		pinata.tick(160) -- 60 s in: the window shut with the round unspent
		t.expect(not attr[ana] and #pinata.hitters() == 0, "the first off-tick unmarks and forgets")
	end)

	-- #1756 bug 5: the burst cards every hitter with their own click count, once.
	t.test("the burst cards every hitter with their own clicks", function()
		local pinata, _, _, _, _, results = make(3)
		local ana, bo = { Name = "ana" }, { Name = "bo" }
		pinata.click(ana, 10)
		pinata.click(ana, 11)
		pinata.click(bo, 12) -- the third hit bursts it
		t.expect(results[ana] and results[ana].score == 2, "ana's card scores her two clicks")
		t.expect(results[bo] and results[bo].score == 1, "bo's card scores his one click")
	end)

	-- The round's HP fixes at spawn, scaled to the players online then (Rules.pinataHits):
	-- `hits` is tuned for a `players`-strong server and never drops below one share.
	t.test("the round's HP scales with who's online when the window opens", function()
		local online = { { Name = "ana" }, { Name = "bo" }, { Name = "cy" } }
		local pinata, bursts, sent = make(30, 10, online)
		pinata.tick(10) -- the window opens on 3 of the tuned-for 10: a 9-hit round
		t.expect(sent.last.left == 9, "30 tuned for 10 shrinks to 9 for 3 online")
		local ana = online[1]
		for i = 1, 8 do
			pinata.click(ana, 10 + i)
		end
		t.expect(#bursts == 0, "eight of nine clicks: still holding")
		pinata.click(ana, 20)
		t.expect(#bursts == 1, "the ninth click bursts it")
		for _ = 1, 7 do
			table.insert(online, { Name = "late" }) -- a full server for the next round
		end
		pinata.tick(210)
		t.expect(sent.last.left == 30, "10 online at the next open restores the tuned 30")
	end)

	-- The model's countdown reads PinataAt/PinataEndsAt (init.server sets them from the
	-- clock dep, like HurricaneAt): the next open while idle, this round's close while on.
	t.test("the clock attributes follow the window's flips", function()
		local pinata, _, _, _, _, _, clock = make()
		pinata.tick(60) -- mid-idle: the first tick announces the next round
		t.expect(clock.n == 1 and clock.at == 100 and clock.ends == 150, "idle: opens at 100")
		pinata.tick(110) -- the window opened
		t.expect(clock.at == 100 and clock.ends == 150, "open: the same round's own close")
		t.expect(clock.n == 2, "one push per flip")
		pinata.tick(120)
		t.expect(clock.n == 2, "no republish while the state holds")
		pinata.tick(160) -- the window shut
		t.expect(clock.at == 200 and clock.ends == 250, "the off-flip points at the next round")
	end)
end
