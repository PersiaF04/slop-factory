--!strict
-- Attention cues (#295 part 19): notification dots on menus holding something new or
-- claimable, a pulse on the best next buy, and an idle nudge that points at the next
-- action after NUDGE_AFTER seconds. A cue clears the moment it is acted on, and at most
-- MAX_VISIBLE are on screen at once. Pure view maths a client binds to its menu frames.

export type Kind = "dot" | "pulse" | "nudge"
export type Cue = { id: string, kind: Kind, on: string, priority: number? } -- `on` is the menu/frame id it marks
export type State = { acted: { [string]: boolean }, idle: number }

local Cues = {}

Cues.MAX_VISIBLE = 3
Cues.NUDGE_AFTER = 20 -- seconds of inactivity before the nudge cue appears

-- The dot cue for a menu entry with something new or claimable.
function Cues.dot(id: string, on: string): Cue
	return { id = id, kind = "dot", on = on }
end

-- The pulse on the best next buy: call with the purchase the game currently recommends.
function Cues.upgrade(on: string): Cue
	return { id = `upgrade:{on}`, kind = "pulse", on = on, priority = 1 }
end

function Cues.new(): State
	return { acted = {}, idle = 0 }
end

-- Mark a cue acted on; it never shows again for that thing (dots re-arrive as new ids).
function Cues.act(state: State, id: string)
	state.acted[id] = true
end

-- `dt` seconds passed; `input` whether the player did anything. The nudge waits for
-- NUDGE_AFTER quiet seconds and points at the game's next action.
function Cues.step(state: State, dt: number, input: boolean): number
	state.idle = if input then 0 else state.idle + dt
	return state.idle
end

-- The idle nudge cue when the player has been quiet long enough, else nil.
function Cues.nudge(state: State, on: string): Cue?
	if state.idle < Cues.NUDGE_AFTER then
		return nil
	end
	return { id = `nudge:{on}`, kind = "nudge", on = on, priority = 0 }
end

-- Which of the offered cues show right now: acted-on ones are gone, higher priority wins
-- when over MAX_VISIBLE, and dots of equal priority keep call order.
function Cues.visible(state: State, cues: { Cue }): { Cue }
	local live = {}
	for _, cue in cues do
		if not state.acted[cue.id] then
			table.insert(live, cue)
		end
	end
	table.sort(live, function(a, b)
		return (b.priority or 0) < (a.priority or 0)
	end)
	return table.move(live, 1, math.min(#live, Cues.MAX_VISIBLE), 1, {})
end

-- A small corner dot on `frame` for one visible cue; the client pulses or nudges by kind.
function Cues.mark(frame: GuiObject, cue: Cue): Frame
	local dot = Instance.new("Frame")
	dot.Name = `Cue:{cue.kind}`
	dot.AnchorPoint, dot.Position = Vector2.new(1, 0), UDim2.fromScale(1, 0)
	dot.Size = UDim2.fromOffset(if cue.kind == "dot" then 12 else 8, 12)
	dot.BackgroundColor3 = Color3.fromHex(if cue.kind == "dot" then "#ff5544" else "#ffc33c")
	dot.BorderSizePixel, dot.ZIndex = 0, 10
	local corner = Instance.new("UICorner")
	corner.CornerRadius, corner.Parent = UDim.new(1, 0), dot
	dot.Parent = frame
	return dot
end

return Cues
