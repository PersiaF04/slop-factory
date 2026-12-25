local LeaderboardPanel = require("../src/LeaderboardPanel")
local StoryKit = require("./StoryKit")

local function entry(rank: number, score: number): any
	return { rank = rank, userId = `player{rank}`, score = score }
end

local function payload(entries: { any }, mine: any?): any
	return { board = "wins", entries = entries, mine = mine }
end

return {
	summary = "Board rows per payload: empty board, caller on and off the page.",
	story = function()
		local root, section = StoryKit.sheet("LeaderboardPanel")
		StoryKit.lines(section("empty"), LeaderboardPanel.rows(payload({})))
		StoryKit.lines(
			section("nearly done"),
			LeaderboardPanel.rows(
				payload({ entry(1, 900), entry(2, 850) }, { rank = 3, userId = "you", score = 820 })
			)
		)
		StoryKit.lines(
			section("complete"),
			LeaderboardPanel.rows(
				payload(
					{ entry(1, 900), entry(2, 850) },
					{ rank = 1, userId = "player1", score = 900 }
				)
			)
		)
		StoryKit.lines(section("reduced motion"), { "rows are plain text — nothing animates" })
		return root
	end,
}
