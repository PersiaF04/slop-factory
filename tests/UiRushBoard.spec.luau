-- UiRushBoard (#1756): the Breeze Rush crown pill renders the sync's top-3 + own rank with
-- the leader in premium, hides outside rounds, hangs in the top band inside the safe area,
-- and the round-end `won` payload maps to the shared ResultCard.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox") :: any
local Board = require("../templates/simulator/src/client/ui/RushBoard")
local Fit = require("../packages/framework/src/device/Fit")
local Layout = require("../packages/framework/src/device/Layout")
local Slots = require("../templates/simulator/src/shared/Slots")
local Theme = require("../templates/simulator/src/shared/Theme")

local function rig()
	local layer = roblox.Instance.new("Frame")
	return Board.new({
		rbx = roblox,
		theme = Theme,
		phone = true,
		layer = layer,
		fit = function() end, -- Fit.rect below proves the slot's placement
		slot = Slots.rushBoard,
		fmt = function(n: number)
			return `f{n}`
		end,
	}),
		layer
end

local ROUND = {
	on = true,
	left = 200,
	board = {
		{ name = "ana", total = 1200 },
		{ name = "bob", total = 800 },
		{ name = "cal", total = 300 },
	},
	mine = { rank = 4, total = 50 },
}

return function(t)
	t.test("the pill renders the top-3 and the player's own rank", function()
		local board, layer = rig()
		board.render(ROUND)
		local root = board.root
		t.expect(root.Visible and root.Parent == layer, "the pill shows while a round runs")
		t.expect(root.Crown.Text == "♛ ana · f1200", "the crown leader's line")
		t.expect(
			root.Crown.TextColor3 == roblox.Color3.fromHex(Theme.base.premium),
			"the leader wears premium gold"
		)
		t.expect(
			root.Row2.Text == "2. bob · f800" and root.Row3.Text == "3. cal · f300",
			"two more"
		)
		t.expect(
			root.Row2.TextColor3 == roblox.Color3.fromHex(Theme.base.chalk),
			"the rest read in chalk"
		)
		t.expect(root.Mine.Text == "You #4 · f50", "the player's own rank")
	end)

	t.test("short boards drop empty rows; no score says so", function()
		local board = rig()
		board.render({ on = true, board = { { name = "ana", total = 9 } }, mine = nil })
		t.expect(not board.root.Row3.Visible, "no third row without a third")
		t.expect(board.root.Mine.Text == "Earn Breeze to place", "unranked prompt")
		board.render({ on = true, board = {}, mine = nil })
		t.expect(board.root.Crown.Text == "No scores yet", "an empty board reads so")
	end)

	t.test("hidden outside rounds", function()
		local board = rig()
		board.render(ROUND)
		t.expect(board.root.Visible, "up during the round")
		board.render({ on = false, board = {}, mine = nil, won = { name = "ana", total = 1 } })
		t.expect(not board.root.Visible, "down when the window shuts")
		board.render(nil)
		t.expect(not board.root.Visible, "a nil payload hides too")
	end)

	t.test("the top-band slot stays inside the safe area", function()
		for _, name in { "phone", "landscape", "tablet", "console" } do
			local s = Fit.SCREENS[name]
			local area = Layout.safeArea(s.viewport, s.topLeft, s.bottomRight)
			local r = Fit.rect(Slots.rushBoard, area)
			t.expect(
				r.x >= area.x and r.x + r.width <= area.x + area.width,
				`{name}: inside the safe area sideways`
			)
			t.expect(
				r.y >= area.y and r.y <= area.y + area.height * 0.15,
				`{name}: hung in the top band`
			)
			t.expect(r.y + r.height <= area.y + area.height, `{name}: inside the safe area`)
		end
		t.expect(Slots.rushBoard.overlay and Slots.rushBoard.group == "front", "a front overlay")
	end)

	t.test("a won payload maps to the ResultCard's result shape", function()
		local payload = {
			won = { name = "ana", total = 1200 },
			mine = { rank = 4, total = 50 },
		}
		local r = Board.result(payload, "bob", "Gale-Head Aura")
		t.expect(r.outcome == "done" and r.score == 1200, "the winner's total counts up")
		t.expect(r.stars == 0 and not r.newBest, "no stamp for fourth")
		t.expect(r.level == "ana" and r.xp == 1200, "the crown line names the winner")
		t.expect(r.rank == 4 and #r.rewards == 0, "own rank, no perk")
		r = Board.result(payload, "ana", "Gale-Head Aura")
		t.expect(r.outcome == "win" and r.newBest and r.stars == 3, "CROWNED + three stars")
		t.expect(r.level == "You" and r.rewards[1].item == "Gale-Head Aura", "the perk line")
		payload.mine = { rank = 2, total = 800 }
		t.expect(Board.result(payload, "bob", "P").stars == 2, "second place takes two")
	end)

	t.test("the simulator mounts RushBoard on RushSync", function()
		local client = fs.readFile("templates/simulator/src/client/init.client.luau")
		t.expect(
			client:find("require(script.ui.RushBoard).mount(env, remotes)", 1, true) ~= nil,
			"mounted"
		)
		local mount = fs.readFile("templates/simulator/src/client/ui/RushBoard.luau")
		t.expect(
			mount:find("RushSync", 1, true) ~= nil and mount:find("card.play", 1, true) ~= nil,
			"the pill listens and the card plays on won"
		)
		t.expect(
			Board.RESULT_TEXT.title == "Breeze Rush" and Board.RESULT_TEXT.newBest == "CROWNED",
			"the card's own strings"
		)
	end)
end
