-- QuestBoard UI (#1180): pooled notes, tab counts, timer, pending and the server's stamp.
local roblox = require("@lune/roblox")
local Board = require("../templates/simulator/src/client/ui/QuestBoard")
local Theme = require("../templates/simulator/src/shared/Theme")
local text = require("../templates/simulator/src/shared/Rules").QUEST_TEXT
local function nop() end
local function id(n: any)
	return n.id
end
local motion = { scale = nop, press = nop, tween = nop }
function motion.spring(_, f: any)
	return { set = f, snap = f }
end
local later, asked, stamps, taps = {}, {}, {}, {}
local deps = { rbx = roblox, theme = Theme, motion = motion, text = text }
deps.notes = require("../templates/simulator/src/shared/QuestBoard")
function deps.delay(_, fn: () -> ())
	table.insert(later, fn)
end
function deps.activated(button: any, fn: () -> ())
	taps[button] = fn
end
local tabs = { { id = "daily", label = "D" }, { id = "weekly", label = "W" } }
local o = { order = 2, tabs = tabs, onTab = nop, goal = id, badge = id, timer = tostring }
function o.claim(n)
	table.insert(asked, n.id)
end
function o.claimed(_, n)
	table.insert(stamps, n.id)
end
local function rows(claimed: boolean?)
	local a = { id = "a", kind = "train", goal = 1, got = 1, claimed = claimed }
	return { a, { id = "b", kind = "earn", goal = 9, got = 0 } }
end

return function(t)
	local board = Board.new(deps, o)
	local function count(key: string, value: string): number
		local n = 0
		for _, d in board.root:GetDescendants() do
			local readable = d:IsA("TextLabel") or key == "Name"
			n += if d:IsA("GuiObject") and d.Visible and readable and d[key] == value then 1 else 0
		end
		return n
	end
	t.test("syncs reuse pooled notes; the tab count and the timer follow", function()
		board.show("daily", rows(), { weekly = 3 })
		t.expect(count("Name", "QuestNote") == 2)
		board.show("weekly", { rows()[2] }, { weekly = 3 })
		t.expect(count("Name", "QuestNote") == 1, "a slot hides")
		t.expect(count("Text", "3") == 1, "the weekly tab's count")
		board.tick()
		t.expect(count("Text", "weekly") == 1, "the open tab's timer")
	end)
	t.test("a tap waits as pending, reopens without a reply, stamps on the server's", function()
		board.show("daily", rows(), {})
		for button, fn in taps do
			if button.Text == text.claim and button.Visible then
				fn()
			end
		end
		t.expect(#asked == 1 and board.count(rows()) == 0, "pending leaves the badge")
		later[1]()
		t.expect(board.count(rows()) == 1, "no reply: the Claim reopens")
		board.show("daily", rows(true), {})
		board.show("daily", rows(true), {})
		t.expect(#stamps == 1 and stamps[1] == "a", "the server's claim stamps once")
	end)
end
