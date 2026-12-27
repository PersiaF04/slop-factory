-- QuestNote (#1180): a pinned paper quest note under the Lune roblox fake, motion gated.
local roblox = require("@lune/roblox")
local QuestNote = require("../templates/simulator/src/client/ui/QuestNote")
local QuestBoard = require("../templates/simulator/src/shared/QuestBoard")
local Theme = require("../templates/simulator/src/shared/Theme")
local text = require("../templates/simulator/src/shared/Rules").QUEST_TEXT

local function land(inst: any, _: string, goal: any)
	for key, v in goal do
		inst[key] = v
	end
end
local function nop() end
local motion = {
	enabled = function()
		return false
	end,
	tween = land,
	scale = nop,
	press = nop,
}
function motion.spring(_, f: any)
	return { set = f, snap = f }
end
return function(t)
	local asked = {}
	local deps = { rbx = roblox, theme = Theme, motion = motion, text = text, phone = true }
	local note = QuestNote.new(deps, {
		onClaim = function(n)
			table.insert(asked, n.id)
		end,
	})
	local function show(row: any, pending: any?)
		row.id, row.kind, row.reward = "a", "train", row.reward or { currency = "Gems", amount = 5 }
		note.set(QuestBoard.notes({ row }, pending)[1], "Train", "5")
	end
	local function find(pred: (any) -> boolean): any
		for _, d in note.frame:GetDescendants() do
			if pred(d) then
				return d
			end
		end
		return nil
	end

	t.test("open shows its count and exactly one glyph, and no Claim", function()
		show({ goal = 10, got = 3, reward = { boost = "luck", minutes = 5 } })
		t.expect(not note.claim.Visible and note.frame.Size.Y.Offset == QuestNote.HEIGHT.phone)
		local holder = find(function(d)
			return d.Name == "Holder"
		end)
		t.expect(holder.boost.Visible and not holder.gem.Visible and not holder.coin.Visible)
		t.expect(find(function(d)
			return d:IsA("TextLabel") and d.Text == "3/10"
		end))
	end)

	t.test("ready asks once through a 44 pt Claim; pending waits and never re-asks", function()
		show({ goal = 2, got = 2 })
		local floor = note.claim:FindFirstChildOfClass("UISizeConstraint")
		t.expect(note.claim.Visible and note.claim.Text == text.claim and floor.MinSize.Y >= 44)
		note.tap()
		show({ goal = 2, got = 2 }, { a = true })
		note.tap()
		t.expect(note.claim.Text == text.wait and #asked == 1 and asked[1] == "a")
	end)

	t.test("claimed hides Claim under the stamp; stamp() lands even when gated", function()
		show({ goal = 2, got = 2, claimed = true })
		local ink = find(function(d)
			return d:IsA("TextLabel") and d.Text == text.stamp
		end)
		t.expect(not note.claim.Visible and ink.Parent.Visible)
		note.stamp()
		t.expect(ink.TextTransparency == 0, "fully inked")
	end)
end
