--!strict
-- WelcomeCard (#1187, part of #1175): the welcome-back card on the #1134 torn-paper panel.
-- The time away reads under the title, the held Breeze counts up on the #1135 Counter, and
-- when the server offered x2 a gold paper stamp slams onto the number and it counts on to
-- the doubled pay; then the claim button pops. A claim only sends the intent: the card
-- closes, with pooled coins flying to the HUD counter, once the server says it paid. Gated
-- motion (reduced motion or Lite) shows the same card still. Built once and reused.
--
--   local card = WelcomeCard.new(env, { theme = Tokens, rules = WelcomeBack })
--   card.root.Parent = layers.get("Panels"); Fit.apply(card.root, Slots.welcome)
--   card.play(WelcomeBack.plan(amount, seconds, double, passName), sendClaim, bindClaim)
--   card.paid(fx.centre(counter))               -- the server paid: coins fly, the card folds
local WelcomeCard = {}

export type Env = {
	rbx: any, -- Instance/UDim2/UDim/Vector2/Color3/Font/Enum
	motion: any, -- env.motion
	fx: any, -- env.fx: coins and centre
	delay: (number, () -> ()) -> (), -- task.delay
	connect: (button: any, fn: () -> ()) -> any, -- button.Activated:Connect (a spec fakes it)
	panel: (title: string) -> (any, any, any), -- PaperPanel.new: card, body, close
	counter: () -> any, -- a Counter for the train currency, its icon included
	parts: any, -- WelcomeParts.new({ rbx, theme, phone }): text, stamp, button
}

function WelcomeCard.new(env: Env, o: { theme: any, rules: any })
	local rbx, motion, Theme, B = env.rbx, env.motion, o.theme, o.rules.BEATS
	local UDim2, t = rbx.UDim2, Theme.base
	local P = env.parts
	local root, body, close = env.panel(o.rules.TEXT.title)
	root.Name, root.Visible, close.Visible = "WelcomeBack", false, false -- claiming is the way out
	P.new("UIListLayout", body, {
		HorizontalAlignment = rbx.Enum.HorizontalAlignment.Center,
		SortOrder = rbx.Enum.SortOrder.LayoutOrder,
		Padding = rbx.UDim.new(0, 4),
	})
	local ink = Theme.textOn(t, "paper")
	local away = P.text(body, "body", ink, 1)
	local streak = P.text(body, "label", ink, 2)
	streak.Name, streak.Visible = "Streak", false
	local kicker = P.text(body, "label", ink, 3)
	for _, line in { away, streak, kicker } do
		line.Size = UDim2.fromScale(1, 0.11)
	end
	-- The number row: the Counter centred, the x2 stamp pinned to its right edge.
	local row = P.new("Frame", body, {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 0.25),
		LayoutOrder = 4,
	})
	local counter = env.counter()
	counter.frame.Size, counter.frame.Parent = UDim2.fromScale(1, 1), row
	local stamp, x2 = P.stamp(row)
	local caption = P.text(body, "label", ink, 5)
	caption.Size = UDim2.fromScale(1, 0.11)
	local button = P.button(body, 6)
	button.Size = UDim2.fromScale(0.7, 0.22)
	local unpress = motion.press(button)

	local gen, sent, onClaim, unbind = 0, false, nil :: (() -> ())?, nil :: (() -> ())?
	local card = { root = root, button = button }
	local function at(seconds: number, fn: () -> ()) -- a beat that a newer play or paid cancels
		local mine = gen
		env.delay(seconds, function()
			if gen == mine then
				fn()
			end
		end)
	end
	local function claim()
		if onClaim and not sent then
			sent = true -- one intent per card; the server pays at most once anyway
			onClaim()
			at(o.rules.CLAIM_WAIT, function() -- no answer (a dropped intent): fold, unpaid here
				card.paid(nil)
			end)
		end
	end
	-- Fill and open the card from a WelcomeBack.plan; `claimed` sends the claim intent.
	function card.play(plan: any, claimed: () -> (), bindClaim: ((() -> ()) -> () -> ())?)
		gen += 1
		onClaim = claimed
		away.Text, kicker.Text, button.Text = plan.away, plan.kicker, plan.button
		streak.Text, streak.Visible = plan.streak or "", plan.streak ~= nil
		x2.Text, caption.Text, caption.Visible =
			plan.stamp or "", plan.caption or "", plan.caption ~= nil
		stamp.Visible, sent = false, false
		local live = motion.enabled()
		counter.set(if live then 0 else plan.total)
		motion.scaleOf(button).Scale = if live then 0 else 1
		root.Visible = true
		motion.open(root)
		if unbind then
			unbind()
		end
		unbind = bindClaim and bindClaim(claim)
		if not live then -- gated: the settled card at once, the seal already on
			stamp.Visible = plan.stamp ~= nil
			return
		end
		at(B.count, function()
			counter.set(plan.amount, true)
		end)
		if plan.stamp then
			at(B.stamp, function() -- the seal slams down from twice its size
				stamp.Visible = true
				motion.scaleOf(stamp).Scale = 1.8
				motion.tween(motion.scaleOf(stamp), "open", { Scale = 1 })
				counter.set(plan.total, true)
			end)
		end
		at(if plan.stamp then B.buttonX2 else B.button, function()
			motion.tween(motion.scaleOf(button), "open", { Scale = 1 })
		end)
	end
	-- The server paid (a claim, or its own auto-claim): coins fly from the number to `to`.
	function card.paid(to: any?)
		if not root.Visible then
			return
		end
		gen += 1
		if unbind then
			unbind()
			unbind = nil
		end
		if to then
			env.fx.coins(env.fx.centre(counter.frame), to, { count = 6, disc = t.premium })
		end
		local mine = gen
		motion.close(root, function()
			if gen == mine then
				root.Visible = false
			end
		end)
	end
	local tap = env.connect(button, claim)
	function card.stop() -- disconnect the card's own connections
		unpress()
		if tap then
			tap:Disconnect()
		end
	end
	return card
end

return table.freeze(WelcomeCard)
