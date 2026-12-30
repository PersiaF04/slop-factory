-- UiQuestPanel (#1756): the phone-first quests panel — "Ready to claim" / "In progress" /
-- "Done" sections by the real claim rule, x/y fraction bars, and a slot inside the
-- safe area. Claim all lands in the stacked follow-up.
local roblox = require("@lune/roblox")
local Board = require("../templates/simulator/src/client/ui/QuestBoard")
local Notes = require("../templates/simulator/src/shared/QuestBoard")
local Theme = require("../templates/simulator/src/shared/Theme")
local text = require("../templates/simulator/src/shared/Rules").QUEST_TEXT
local Fit = require("../packages/framework/src/device/Fit")
local Layout = require("../packages/framework/src/device/Layout")
local Slots = require("../templates/simulator/src/shared/Slots")
local function nop() end
local motion = { scale = nop, press = nop, tween = nop }
function motion.spring(_, f: any)
	return { set = f, snap = f }
end
local deps =
	{ rbx = roblox, theme = Theme, motion = motion, text = text, notes = Notes, phone = true }
deps.delay = nop
local function id(n: any)
	return n.id
end
local function slate() -- one open, two claimable and one claimed pick, in slate order
	return {
		{ id = "a", goal = 10, got = 3 },
		{ id = "b", goal = 4, got = 4 },
		{ id = "c", goal = 2, got = 2 },
		{ id = "d", goal = 5, got = 5, claimed = true },
	}
end
local function find(root: any, pred: (any) -> boolean): any
	for _, d in root:GetDescendants() do
		if pred(d) then
			return d
		end
	end
	return nil
end
local function rig()
	local o = { order = 2, onTab = nop, claimed = nop, goal = id, badge = id, timer = tostring }
	o.tabs, o.claim = { { id = "d", label = "D" } }, nop
	return Board.new(deps, o)
end

return function(t)
	t.test("sections follow the claim rule; the board pins notes under them", function()
		local s = Notes.sections(Notes.notes(slate()))
		t.expect(#s == 3 and s[1].id == "ready" and s[2].id == "active" and s[3].id == "done")
		t.expect(s[1].notes[2].id == "c" and s[3].notes[1].id == "d", "slate order kept")
		-- A tapped note is pending: it waits under In progress until the server answers.
		t.expect(Notes.sections(Notes.notes(slate(), { b = true }))[1].notes[1].id == "c")
		local board = rig()
		board.show("d", slate(), {})
		local heads, shown = {}, {}
		for _, d in board.root:GetDescendants() do
			if d.Name == "QuestSection" and d.Visible then
				heads[#heads + 1] = d
			elseif d.Name == "QuestNote" and d.Visible then
				shown[#shown + 1] = d
			end
		end
		table.sort(shown, function(x, y)
			return x.LayoutOrder < y.LayoutOrder
		end)
		local seq = {}
		for _, n in shown do -- the got/goal count proves which pooled note it is
			seq[#seq + 1] = find(n, function(x)
				return x:IsA("TextLabel") and string.find(x.Text, "/") ~= nil
			end).Text
		end
		t.expect(#heads == 3 and table.concat(seq, ",") == "4/4,2/2,3/10,5/5", "ready first")
		local track = find(shown[3], function(x)
			return x.ClipsDescendants
		end)
		local fill = track:FindFirstChildOfClass("Frame").Size.X.Scale
		t.expect(math.abs(fill - 0.3) < 0.01, "the bar paints the fraction")
	end)

	t.test("the panel slot fits the safe area on every screen", function()
		for name, s in Fit.SCREENS do
			local a = Layout.safeArea(s.viewport, s.topLeft, s.bottomRight)
			local r = Fit.rect(Slots.panel, a)
			t.expect(
				r.x >= a.x
					and r.y >= a.y
					and r.x + r.width <= a.x + a.width
					and r.y + r.height <= a.y + a.height,
				`{name}: inside`
			)
		end
	end)
end
