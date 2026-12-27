--!strict
-- The Quests card's hub notice board (#1180): Daily and Weekly tabs, plus the Tempest
-- questline's tab while its event runs, on ui/QuestBoard. It reads only what QuestSync and
-- EventQuestSync pushed; Claim fires ClaimQuest or ClaimEventQuest, and the server pays once.
-- The Quests tile's dot (ActionStack) counts every tab, and the timer ticks once a second.
--
--   local card = QuestCard.new(deps)   -- deps: the board's, plus the wiring below
--   card.render(slates, eventRows)     -- on every sync, tab change or event window flip
local Board = require("./ui/QuestBoard")
local QuestCard = {}

function QuestCard.new(d: any)
	local R, text = d.rules, d.rules.QUEST_TEXT
	local tabs =
		{ { id = "daily", label = text.challenges }, { id = "weekly", label = text.weekly } }
	if d.config.event then
		table.insert(tabs, { id = "tempest", label = text.event })
	end
	local tab, slates, event = "daily", nil :: any, {} :: { any }
	local card: any = {}
	local function window(): (boolean, number)
		if not d.config.event then
			return false, 0
		end
		return R.event(d.config, d.now(), d.placeId)
	end
	local function rows(id: string): { any }
		return if id == "tempest" then event else d.notes.rows(slates and slates[id])
	end
	local board = Board.new(d, {
		parent = d.list,
		order = 2,
		tabs = tabs,
		onTab = function(id: string)
			tab = id
			card.render()
		end,
		goal = function(n: any): string
			return n.text or R.questText(n, d.config.train.currency)
		end,
		badge = function(n: any): string
			return R.questBadge(n.reward)
		end,
		timer = function(id: string): string
			if id == "tempest" then
				local _, s = window()
				return string.format(
					R.TEMPEST_TEXT.left,
					s // 86400,
					s % 86400 // 3600,
					s % 3600 // 60
				)
			end
			return string.format(text.resets, d.notes.clock(d.quests.resetsIn(id, d.now())))
		end,
		claim = function(n: any)
			if tab == "tempest" then
				d.claimEvent(n.id)
			else
				d.claim(n.id)
			end
			card.render() -- the tap leaves the present button's count while it waits
		end,
		claimed = d.claimed, -- (note frame, note): the server confirmed; sound and coins
	})

	function card.render(newSlates: any?, newEvent: any?)
		slates = newSlates or slates
		event = if type(newEvent) == "table" then newEvent else event
		local on = window()
		board.hideTab("tempest", not on) -- the tab folds away between event windows
		tab = if tab == "tempest" and not on then "daily" else tab
		local counts, total = {}, 0
		for _, t in tabs do
			counts[t.id] = if t.id ~= "tempest" or on then board.count(rows(t.id)) else 0
			total += counts[t.id]
		end
		d.dot(total) -- the stack's Quests tile hides its dot at 0
		board.show(tab, rows(tab), counts)
	end
	local function beat()
		if d.card.Visible then
			board.tick()
		end
		d.delay(1, beat)
	end
	d.delay(1, beat)
	return card
end

-- In game: fill the board's dependencies from ReplicatedStorage, so init.client.luau passes
-- only its own locals (env, the card's list, the tile's dot, remotes, sfx, gui, settings and the
-- present button the payout's coins fly to). Lune specs call new() with fakes instead.
function QuestCard.mount(ctx: any)
	local shared, framework =
		game:GetService("ReplicatedStorage").Simulator,
		game:GetService("ReplicatedStorage").Framework
	local Feedback = require(framework.Feedback) :: any
	local d = table.clone(ctx)
	d.rbx, d.motion, d.theme = ctx.env.rbx, ctx.env.motion, require(shared.Theme)
	d.notes, d.rules, d.config =
		require(shared.QuestBoard), require(shared.Rules), require(shared.Config)
	d.quests, d.text = require(framework.Quests), d.rules.QUEST_TEXT
	d.phone = (require(framework.device.Device) :: any).read().smallScreen
	d.placeId, d.now, d.delay = game.PlaceId, os.time, task.delay
	function d.activated(b: GuiButton, fn: () -> ())
		b.Activated:Connect(fn)
	end
	function d.claim(id: string)
		ctx.remotes.ClaimQuest:FireServer(id)
	end
	function d.claimed(_, n: any) -- the server confirmed: the payout's sound and coins
		ctx.sfx.play("buy")
		local fx = { amount = n.reward.amount or 0, target = ctx.target, settings = ctx.settings }
		fx.quiet = true
		Feedback.play(ctx.gui, "Quest", "reward", fx)
	end
	return QuestCard.new(d)
end

return table.freeze(QuestCard)
