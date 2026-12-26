local FakeClient = require("./device/FakeClient")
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

	t.test("panel mounts on fake Instances and asks for the open board", function()
		local gui = FakeClient.make("ScreenGui", {})
		local asks, sync, bound = {}, FakeClient.signal(), {}
		local remotes = {
			LeaderboardRequest = {
				FireServer = function(_, board, page)
					table.insert(asks, { board = board, page = page })
				end,
			},
			LeaderboardSync = { OnClientEvent = sync },
		}
		local savedUi = LeaderboardPanel.ui
		LeaderboardPanel.ui = FakeClient.ui
		local mounted = LeaderboardPanel.mount(remotes, {
			boards = { { id = "cash", title = "Cash" }, { id = "wins", title = "Wins" } },
		}, { gui = gui, cas = FakeClient.cas(bound) })
		LeaderboardPanel.ui = savedUi

		t.expect(gui.ScreenInsets == "ScreenInsets.CoreUISafeInsets")
		t.expect(#mounted.tabs == 2 and mounted.root.Parent == gui)
		t.expect(mounted.gear._children[2].MinSize.x == 44, "touch floor on the gear")

		t.expect(mounted.root.Visible == false, "starts closed")
		mounted.gear.Activated:Fire()
		t.expect(mounted.root.Visible == true and asks[1].board == "cash", "open asks board 1")

		sync:Fire({ board = "cash", page = 1, entries = { { rank = 1, userId = 5, score = 9 } } })
		t.expect(mounted.list._children[1].Text == "#1  5  9", "row from the reply")
		sync:Fire({ board = "wins", page = 1, entries = {} })
		t.expect(#mounted.list._children == 1, "other board's reply ignored")

		mounted.tabs[2].Activated:Fire()
		t.expect(asks[2].board == "wins", "tab switches and asks")
		sync:Fire({
			board = "wins",
			page = 1,
			entries = {},
			mine = { userId = 7, rank = 4, score = 1 },
		})
		t.expect(mounted.list._children[2].Text == "You #4  1", "own row under empty row")

		bound.LeaderboardsMenu("LeaderboardsMenu", "UserInputState.Begin")
		t.expect(mounted.root.Visible == false, "action toggles closed")
		bound.LeaderboardsMenu("LeaderboardsMenu", "UserInputState.End")
		t.expect(mounted.root.Visible == false, "the release leaves it as the press did")
	end)

	t.test("a menu-hosted panel draws no gear and asks when toggled open (#722)", function()
		local gui = FakeClient.make("ScreenGui", {})
		local asks = {}
		local remotes = {
			LeaderboardRequest = {
				FireServer = function(_, board)
					table.insert(asks, board)
				end,
			},
			LeaderboardSync = { OnClientEvent = FakeClient.signal() },
		}
		local touch, cas = nil, FakeClient.cas({})
		function cas.BindAction(_, _, _, button)
			touch = button
		end
		local savedUi = LeaderboardPanel.ui
		LeaderboardPanel.ui = FakeClient.ui
		local mounted = LeaderboardPanel.mount(
			remotes,
			{ boards = { { id = "cash", title = "Cash" } } },
			{ gui = gui, menu = true, cas = cas }
		)
		LeaderboardPanel.ui = savedUi
		t.expect(mounted.gear == nil and mounted.root.Visible == false, "no gear, closed")
		t.expect(touch == false, "the menu icon is its touch button, so CAS draws none")
		mounted.toggle()
		t.expect(mounted.root.Visible == true and asks[1] == "cash", "the menu opens it")
	end)
end
