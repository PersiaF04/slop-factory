local LeaderboardPanel = require("../packages/framework/src/LeaderboardPanel")

return function(t)
	t.test("rows list the page, then the caller's own row when off it", function()
		local texts = LeaderboardPanel.rows({
			entries = {
				{ rank = 1, userId = 1, score = 50 },
				{ rank = 2, userId = 2, score = 40 },
			},
			mine = { userId = 7, rank = 9, score = 5 },
		})
		t.expect(texts[1] == "#1  1  50" and texts[2] == "#2  2  40", "page rows")
		t.expect(texts[3] == "You #9  5", "own row marked you")
	end)

	t.test("an empty page shows the empty row; own row on page is not repeated", function()
		t.expect(LeaderboardPanel.rows({})[1] == "No scores yet")
		local onPage = LeaderboardPanel.rows({
			entries = { { rank = 1, userId = 7, score = 9 } },
			mine = { userId = 7, rank = 1, score = 9 },
		})
		t.expect(#onPage == 1, "caller already listed")
	end)
end
