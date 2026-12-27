-- QuestCard (#1180): the Quests card's board wiring — tabs, counts, timer, claim routing.
local roblox = require("@lune/roblox")
local QuestCard = require("../templates/simulator/src/client/QuestCard")
local Rules = require("../templates/simulator/src/shared/Rules")
local Quests = require("../packages/framework/src/Quests")

local function nop() end
local motion = { scale = nop, press = nop, tween = nop }
function motion.spring(_, f: any)
	return { set = f, snap = f }
end
local GEMS = { currency = "Gems", amount = 5 }
local function slate(id: string, got: number)
	local pick = { id = id, kind = "train", goal = 2, reward = GEMS }
	return { picks = { pick }, progress = { [id] = got }, claimed = {} }
end

local function rig(eventOn: boolean)
	local open = eventOn
	local rules = setmetatable({
		event = function()
			return open, 3 * 3600
		end,
	}, { __index = Rules })
	local d: any = { rbx = roblox, motion = motion, quests = Quests, delay = nop, claimed = nop }
	d.theme = require("../templates/simulator/src/shared/Theme")
	d.text, d.rules = Rules.QUEST_TEXT, rules
	d.notes = require("../templates/simulator/src/shared/QuestBoard")
	d.config = { train = { currency = "Breeze" }, event = if eventOn then {} else nil }
	d.card, d.asked, d.taps = { Visible = true }, {}, {}
	function d.dot(n: number) -- the stack tile's dot (ActionTile.dot)
		d.shown = n
	end
	d.now = os.time
	function d.activated(b: any, fn: () -> ())
		d.taps[b] = fn
	end
	function d.claim(id: string)
		table.insert(d.asked, "quest:" .. id)
	end
	function d.claimEvent(id: string)
		table.insert(d.asked, "event:" .. id)
	end
	return QuestCard.new(d), d, function(on: boolean)
		open = on
	end
end
local function tap(d: any, label: string)
	for b, fn in d.taps do
		if b.Text == label and b.Visible then
			fn()
		end
	end
end

return function(t)
	t.test("the tile's dot counts every tab; Claim asks ClaimQuest", function()
		local card, d = rig(false)
		card.render({ daily = slate("a", 2), weekly = slate("w", 2) })
		t.expect(d.shown == 2)
		tap(d, Rules.QUEST_TEXT.claim)
		t.expect(#d.asked == 1 and d.asked[1] == "quest:a" and d.shown == 1)
	end)

	t.test(
		"the Tempest tab shows in its window, claims through ClaimEventQuest, then folds",
		function()
			local card, d, setOpen = rig(true)
			card.render(
				{ daily = slate("a", 0) },
				{ { id = "x", text = "Glide", kind = "glide", goal = 1, got = 1 } }
			)
			t.expect(d.shown == 1, "the event step counts")
			tap(d, Rules.QUEST_TEXT.event)
			tap(d, Rules.QUEST_TEXT.claim)
			t.expect(d.asked[1] == "event:x")
			setOpen(false)
			card.render()
			t.expect(d.shown == 0, "a closed window counts nothing")
		end
	)

	t.test("note badges read short amounts, boost minutes or banked hatches", function()
		t.expect(Rules.questBadge({ currency = "Gems", amount = 1500 }) == Rules.abbreviate(1500))
		t.expect(Rules.questBadge({ boost = "luck", minutes = 10 }) == "10m")
		t.expect(Rules.questBadge({ boost = { mult = 2, minutes = 30 }, hat = "pan" }) == "30m")
		t.expect(
			Rules.questBadge({ hatch = 1 }) == "x1" and Rules.questBadge({ title = "T" }) == ""
		)
	end)
end
