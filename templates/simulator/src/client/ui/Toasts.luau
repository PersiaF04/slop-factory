--!strict
-- Toasts (#1202, part of the #1175 UI upgrade): the HUD's toast stack in the notice slot, on
-- shared/ToastStack's rules. The top toast is a ToastCard (paper, its colour on a tab); up
-- to two more wait behind it as a peeking deck, so the stack never covers the goal line. A new
-- toast slides in from the right, a leaving one slides out, a fresh one on top pulses; a tap
-- on the top card dismisses it. POOL cards are built once and reused: posting never builds
-- instances and nothing runs per frame. Reduced motion snaps every move (Motion's gate).
--
--   local toasts = Toasts.new(env, frameAtTheNoticeSlot, NOTICE_ORDER) -- env.stack: ToastStack
--   toasts.post("pull", "Ana pulled a Legendary!", "#ffd43b", true) -- nil text clears it
local ToastCard = require("./ToastCard")

local Toasts = {}

Toasts.POOL = 4 -- ToastStack.MAX shown, plus one card sliding out
Toasts.PEEK = 7 -- px each waiting card shows under the one above it
Toasts.DEPTH = 0.05 -- each waiting card is this much smaller

-- bind(button, fn) connects a tap and returns its disconnect.
export type Env = { rbx: any, theme: any, motion: any, stack: any, bind: any, phone: boolean? }

function Toasts.new(env: Env, parent: any, order: { string })
	local UDim2, motion, ToastStack = env.rbx.UDim2, env.motion, env.stack
	local stack = ToastStack.new(order)
	local cards, conns, render = {}, {}, nil :: any
	for i = 1, Toasts.POOL do
		local card = ToastCard.new(env, parent, i) :: any
		card.gen = 0
		table.insert(cards, card)
		table.insert(
			conns,
			env.bind(card.hit, function() -- touch, click; the gamepad's toasts time out
				if card.rank == 1 and card.kind and ToastStack.dismiss(stack, card.kind) then
					render()
				end
			end)
		)
	end
	local OFF = UDim2.new(1.5, 0, 0, 0) -- device-check: ignore (slide start/end, off the slot's right)
	local function pose(rank: number): UDim2
		return UDim2.new(0.5, 0, 0, (rank - 1) * Toasts.PEEK) -- device-check: ignore (the deck's step inside the slot)
	end
	local function leave(card: any)
		card.kind, card.rank, card.gen = nil, nil, card.gen + 1
		local gen = card.gen
		local tween = motion.tween(card.hit, "close", { Position = OFF })
		local function gone()
			if card.gen == gen then
				card.hit.Visible = false
			end
		end
		if tween then
			tween.Completed:Once(gone)
		else
			gone()
		end
	end
	function render(fresh: string?)
		local shown, at = ToastStack.visible(stack), {}
		for i, toast in shown do
			at[toast.kind] = i
		end
		for _, card in cards do
			if card.kind and not at[card.kind] then
				leave(card)
			end
		end
		for rank, toast in shown do
			local card
			for _, c in cards do
				card = if c.kind == toast.kind then c else card
			end
			if not card then -- a hidden card, else one still sliding out
				for _, c in cards do
					card = if not c.kind and (not card or not c.hit.Visible) then c else card
				end
				card.gen += 1
				card.kind, card.hit.Visible = toast.kind, true
				card.hit.Position = OFF
			end
			local moved = card.rank ~= rank
			card.rank = rank
			ToastCard.paint(env, card, toast, rank)
			if moved then -- a tick that keeps its place starts no tween
				motion.tween(card.hit, "open", { Position = pose(rank) })
				motion.tween(card.depth, "open", { Scale = 1 - Toasts.DEPTH * (rank - 1) })
			end
			if rank == 1 and fresh == toast.kind then
				motion.scale(card.face, "pulse")
			end
		end
	end
	local toasts = {}
	-- Post `kind`'s toast (nil text clears it); `timed` marks a fresh event (it pulses on top).
	-- A minigame session (#1761) hides the deck and holds new posts; they flush on clear.
	local inGame = false
	type Held = { kind: string, text: string?, colour: string?, timed: boolean? }
	local queued = {} :: { Held }
	function toasts.post(kind: string, text: string?, colour: string?, timed: boolean?)
		if inGame then
			if #queued < 12 then
				table.insert(queued, { kind = kind, text = text, colour = colour, timed = timed })
			end
			return
		end
		if ToastStack.post(stack, kind, text, colour, timed) then
			render(if timed then kind else nil)
		end
	end
	function toasts.yield(active: boolean)
		inGame = active
		parent.Visible = not active
		if not active then
			for _, q in queued do
				toasts.post(q.kind, q.text, q.colour, q.timed)
			end
			table.clear(queued)
		end
	end
	-- A timed toast's end: clear `kind` only while it still shows `text`.
	function toasts.expire(kind: string, text: string)
		local live = stack.live[kind]
		if live and live.text == text then
			toasts.post(kind, nil)
		end
	end
	-- The kind whose card is on top (its text is the one that reads), or nil.
	function toasts.top(): string?
		return ToastStack.top(stack)
	end
	function toasts.stop()
		for _, off in conns do
			off()
		end
	end
	return toasts
end

return Toasts
