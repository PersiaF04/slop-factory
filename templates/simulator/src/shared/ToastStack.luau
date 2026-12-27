--!strict
-- ToastStack (#1202, part of the #1175 UI upgrade): the pure rules of the HUD's toast stack,
-- which replaces the one notice line. One toast per kind (a kind's new text replaces its old
-- one in place), kinds ranked by `order` (the most urgent first), identical text shown once
-- (the higher kind keeps it), at most MAX on screen. A tap dismisses a kind: it stays hidden
-- while that kind only ticks (a live countdown re-posting), and comes back once the kind is
-- cleared or posts a fresh timed toast. Client-only: it shows what the server already sent.
--
--   local stack = ToastStack.new({ "reveal", "pull", "event" })
--   ToastStack.post(stack, "pull", "Ana pulled a Legendary!", "#ffd43b", true)
--   ToastStack.dismiss(stack, "pull")
--   for _, toast in ToastStack.visible(stack) do ... end -- { kind, text, colour }
local ToastStack = {}

ToastStack.MAX = 3 -- toasts on screen at once

export type Toast = { kind: string, text: string, colour: string? }
export type Stack = {
	order: { string },
	live: { [string]: Toast },
	dismissed: { [string]: boolean },
}

function ToastStack.new(order: { string }): Stack
	return { order = order, live = {}, dismissed = {} }
end

-- Post `text` as `kind`'s toast (nil clears it). `timed` marks a fresh event, which lifts a
-- dismissal; an untimed post (a countdown tick) keeps the kind dismissed. Returns true when
-- the kind's toast changed.
function ToastStack.post(
	stack: Stack,
	kind: string,
	text: string?,
	colour: string?,
	timed: boolean?
): boolean
	assert(table.find(stack.order, kind), `ToastStack: unknown kind {kind}`)
	local old, lifted = stack.live[kind], timed and stack.dismissed[kind]
	if not text then
		stack.live[kind], stack.dismissed[kind] = nil, nil
		return old ~= nil
	end
	if timed then
		stack.dismissed[kind] = nil
	end
	if old and old.text == text and old.colour == colour then
		return lifted == true -- the same text, back from a dismissal
	end
	stack.live[kind] = { kind = kind, text = text :: string, colour = colour }
	return true
end

-- Hide `kind` until it is cleared or posts a timed toast. Returns true when it was showing.
function ToastStack.dismiss(stack: Stack, kind: string): boolean
	if not stack.live[kind] or stack.dismissed[kind] then
		return false -- nothing on screen: a stale tap never hides a later toast
	end
	stack.dismissed[kind] = true
	return true
end

-- The toasts to draw, top first: by kind order, dismissed kinds and repeated text skipped.
function ToastStack.visible(stack: Stack): { Toast }
	local out, seen = {}, {}
	for _, kind in stack.order do
		local toast = stack.live[kind]
		if toast and not stack.dismissed[kind] and not seen[toast.text] then
			seen[toast.text] = true
			table.insert(out, toast)
			if #out == ToastStack.MAX then
				break
			end
		end
	end
	return out
end

-- The kind of the top toast, the only one whose text reads (ToastCard), or nil when none shows.
function ToastStack.top(stack: Stack): string?
	local top = ToastStack.visible(stack)[1]
	return if top then top.kind else nil
end

return table.freeze(ToastStack)
