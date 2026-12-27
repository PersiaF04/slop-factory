-- The leaderboards card's rows (#1210) under the Lune roblox library: a pool built once,
-- medals and your own row coloured from Theme, unused strips hidden, fresh rows popped in.
local roblox = require("@lune/roblox")
local HubBoards = require("../templates/simulator/src/shared/HubBoards")
local Theme = require("../templates/simulator/src/shared/Theme")
local LeaderRows = require("../templates/simulator/src/client/ui/LeaderRows")

return function(t)
	t.test("draws medals and your row, hides the rest, pops only fresh rows", function()
		local pops, later = 0, {}
		local motion = {
			scale = function(_, name)
				pops += if name == "open" then 1 else 0
			end,
		}
		local rows = LeaderRows.new({ rbx = roblox, motion = motion }, { theme = Theme, count = 4 })
		t.expect(#rows.rows == 4 and #rows.list:GetChildren() == 5, "four strips and a layout")
		local entries = { { userId = 1, score = 9, rank = 1 }, { userId = 2, score = 5, rank = 2 } }
		local mine = { userId = 3, score = 1, rank = 7 }
		local drawn = HubBoards.rows(entries, { ["1"] = "Ada" }, mine, tostring)
		local function delay(_, fn)
			table.insert(later, fn)
		end
		rows.draw(drawn, HubBoards.rankText, true, delay)
		for _, fn in later do
			fn()
		end
		local first, you = rows.rows[1], rows.rows[3]
		t.expect(first.name.Text == "Ada" and first.rank.Text == "#1" and first.score.Text == "9")
		t.expect(first.disc.BackgroundTransparency == 0)
		t.expect(first.disc.BackgroundColor3 == roblox.Color3.fromHex(Theme.base.premium))
		t.expect(you.name.Text == "Flyer (You)" and you.rank.Text == "-")
		t.expect(you.disc.BackgroundTransparency == 1)
		t.expect(you.edge.Color == roblox.Color3.fromHex(Theme.base.accent))
		t.expect(not rows.rows[4].frame.Visible and pops == 3)
		rows.draw({}, HubBoards.rankText, false, delay)
		t.expect(not first.frame.Visible and pops == 3, "nothing shown, nothing popped")
	end)
	t.test("the kit's text never drops under 14 px", function()
		local kit = LeaderRows.kit({ rbx = roblox }, Theme, true)
		local label = kit.text("TextLabel", "body", nil, {})
		t.expect(label.TextSize >= 14 and label:FindFirstChildOfClass("UITextSizeConstraint"))
	end)
end
