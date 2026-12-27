--!strict
-- GoalCard (#1178): one pooled paper task card on the Goals board (chrome from GoalCardArt),
-- restyled in place per state. Open shows the percent. Ready shows a Ready! chip and a Go
-- button, with a premium glow and a bounce every BEAT s. Done shows the Done! stamp, which
-- thumps down once. The bar springs on env.motion, and gated motion snaps to the same end state.
--
--   local card = GoalCard.new(env, { text = Rules.GOAL_TEXT, icons = GoalIcons, bind = bind, onGo = go })
--   card.root.Parent = list
--   card.show({ id, kind, text, fill, state }, os.clock())   -- or card.show(nil) to hide
local GoalCardArt = require("./GoalCardArt")

local GoalCard = {}

GoalCard.BEAT = 1.4 -- s between a ready card's bounces

export type Env = { rbx: any, theme: any, motion: any, phone: boolean? }
export type Opts = {
	text: any, -- Rules.GOAL_TEXT
	icons: any, -- shared/GoalIcons
	bind: (button: any, fn: () -> ()) -> () -> (), -- Activated, returning a disconnect
	onGo: (kind: string) -> (),
}

function GoalCard.new(env: Env, opts: Opts)
	local rbx, Theme, motion, text = env.rbx, env.theme, env.motion, opts.text
	local tokens, UDim2 = Theme.base, rbx.UDim2
	local function hex(token: string): any
		return rbx.Color3.fromHex(tokens[token])
	end
	local parts = GoalCardArt.build(env, text)
	local root, face, edge, medal, title =
		parts.root, parts.face, parts.edge, parts.medal, parts.title
	local fill, chip, go, stamp = parts.fill, parts.chip, parts.go, parts.stamp
	local spring = motion.spring(0, function(x: number)
		fill.Size = UDim2.fromScale(math.clamp(x, 0, 1), 1)
	end)
	local self: any = { root = root, id = "", kind = "", state = "", lit = false, beat = 0 }
	local drops = {
		motion.press(go),
		opts.bind(go, function()
			if self.state == "ready" then
				opts.onGo(self.kind)
			end
		end),
	}
	function self.show(card: any?, now: number?)
		root.Visible = card ~= nil
		if not card then
			self.id, self.state = "", ""
			return
		end
		local wasReady, wasDone = self.state == "ready", self.state == "done"
		local ready, done = card.state == "ready", card.state == "done"
		if card.kind ~= self.kind then
			self.kind = card.kind
			GoalCardArt.paint(env, parts, opts.icons, card.kind)
		end
		if card.id ~= self.id then
			spring.snap(card.fill) -- a new goal arrives at its real progress
		else
			spring.set(card.fill)
		end
		self.id, self.state, title.Text = card.id, card.state, card.text
		go.Visible, stamp.Visible, chip.Visible = ready, done, not done
		chip.Text = if ready
			then text.ready
			else string.format(text.percent, math.floor(card.fill * 100))
		chip.Position = if ready
			then UDim2.new(1, -10, 0, 14) -- device-check: ignore (inside a slot-placed card)
			else UDim2.new(1, -10, 0.5, 0) -- device-check: ignore (inside a slot-placed card)
		chip.TextColor3 = hex(if ready then "skyDeep" else "ink")
		fill.BackgroundColor3 = hex(if ready or done then "buy" else "accent")
		face.BackgroundColor3 = if done
			then rbx.Color3.fromHex(Theme.mix(tokens.paper, tokens.kraft, 0.3))
			else hex("paper")
		edge.Color = hex(if ready then "premium" else "ink")
		edge.Thickness = if ready then Theme.stroke.bold else Theme.stroke.regular
		title.TextTransparency = if done then 0.35 else 0
		if done and not wasDone then
			motion.scale(stamp, "pulse") -- the stamp thumps down
		elseif ready and (not wasReady or (now or 0) >= self.beat) then
			-- the glow breathes between beats; under reduced motion it holds lit
			self.beat, self.lit = (now or 0) + GoalCard.BEAT, not self.lit or not motion.enabled()
			motion.scale(medal, "pulse") -- the bounce; gated, it rests at scale 1
			motion.tween(edge, "fade", { Transparency = if self.lit then 0 else 0.45 })
		elseif not ready then
			self.lit, edge.Transparency = false, 0
		end
	end

	function self.stop()
		for _, drop in drops do
			drop()
		end
		spring.stop()
		root:Destroy()
	end
	return self
end

return table.freeze(GoalCard)
