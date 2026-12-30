-- DefenceVote spec (#1893 L5's server half): casting and re-picking move the tally,
-- the 15 s window closes the vote, most-voted wins and ties go to the least-recently
-- played board — nobody voting rotates the list on its own. The maps list is faked
-- so the spec doesn't wait on L4's boards.
local DefenceVote = require("../templates/simulator/src/server/DefenceVote")

local MAPS = {
	ORDER = { "meadow", "cliff", "fort" },
	MAPS = { meadow = {}, cliff = {}, fort = {} },
}

local function session()
	local t = 0
	local vote = DefenceVote.new(MAPS, function()
		return t
	end)
	return vote, function(dt)
		t += dt
	end
end

return function(t)
	t.test("cast tallies one pick each; a re-pick moves the vote", function()
		local vote = session()
		t.expect(vote.cast("ana", "meadow"))
		t.expect(vote.cast("bo", "cliff"))
		t.expect(vote.cast("bo", "fort"), "re-picking is allowed")
		t.expect(not vote.cast("cy", "swamp"), "an id off ORDER is refused")
		local votes = vote.tally()
		t.expect(
			votes.meadow == 1 and not votes.cliff and votes.fort == 1,
			"expected meadow 1, fort 1"
		)
	end)
	t.test("the 15 s window closes casts and the state feed", function()
		local vote, advance = session()
		t.expect(vote.open())
		advance(DefenceVote.SECONDS + 0.01)
		t.expect(not vote.open() and vote.left() == 0, "the window should be shut")
		t.expect(not vote.cast("ana", "meadow"), "a cast after the window is refused")
	end)
	t.test("stateFor carries votes, my pick and the clock", function()
		local vote = session()
		vote.cast("ana", "fort")
		local s = vote.stateFor("ana")
		t.expect(
			s.votes.fort == 1 and s.mine == "fort" and s.left == 15,
			`stateFor: {s.mine} {s.left}`
		)
		t.expect(not vote.stateFor("bo").mine, "an unvoted player has no pick")
	end)
	t.test("most votes wins; a tie goes to the least-recent board", function()
		local vote = session()
		vote.cast("ana", "fort")
		vote.cast("bo", "fort")
		vote.cast("cy", "meadow")
		t.expect(vote.winner({}) == "fort", "2-1 should pick fort")
		-- A tie between meadow (played run 2) and fort (played run 5): meadow is older.
		local tie = DefenceVote.new(MAPS, os.clock)
		tie.cast("ana", "meadow")
		tie.cast("bo", "fort")
		t.expect(
			tie.winner({ meadow = 2, fort = 5 }) == "meadow",
			"the least-recent map takes the tie"
		)
	end)
	t.test("nobody voting rotates to the least-recent board", function()
		local vote = session()
		t.expect(vote.winner({}) == "meadow", "nothing played yet picks ORDER's first")
		t.expect(vote.winner({ meadow = 1 }) == "cliff", "meadow just played rotates on")
		t.expect(
			vote.winner({ meadow = 1, cliff = 2, fort = 3 }) == "meadow",
			"a full history reopens the oldest"
		)
	end)
end
