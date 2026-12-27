--!strict
-- IdleMotion (#1144): the HUD's quiet idle motion, starting with a hanging sail's sway. Each
-- piece is ONE Motion.IDLE tween that the engine repeats (no per-frame Lua). A check every CHECK
-- seconds pauses it while the piece is hidden, and stops it back at rest under reduced motion or
-- Effects: Lite. Display only: nothing here touches what the server grants.
--
--   local idle = IdleMotion.new(deps)
--   idle.sway(questLine)

local IdleMotion = {}

IdleMotion.CHECK = 0.5 -- seconds between the shown / gate checks

export type Deps = {
	motion: any, -- env.motion: enabled, loop
	loops: any, -- Motion.IDLE: each loop's size
	tweens: any, -- TweenService
	delay: (number, () -> ()) -> any, -- task.delay
}

-- Whether `gui` draws: it and every GuiObject above it Visible, under an Enabled ScreenGui.
function IdleMotion.shown(gui: any): boolean
	local node = gui
	while node do
		if node:IsA("LayerCollector") then
			return node.Enabled
		elseif node:IsA("GuiObject") and not node.Visible then
			return false
		end
		node = node.Parent
	end
	return false
end

function IdleMotion.new(d: Deps): any
	local motion = d.motion
	-- Each entry: the piece `gui`, its loop `name`, `start()` (sets the from-state, returns the
	-- goal), `rest()` (puts it back) and an optional tween `target` other than the piece.
	local entries: { any } = {}
	local alive = true

	local function stop(e: any)
		if e.tween then
			e.tween:Cancel()
			e.tween, e.state = nil, nil
			e.rest()
		end
	end
	local function check(e: any)
		if not motion.enabled() then
			return stop(e)
		end
		local want = if IdleMotion.shown(e.gui) then "play" else "pause"
		if want == e.state or (want == "pause" and not e.tween) then
			return
		end
		e.tween = e.tween or d.tweens:Create(e.target or e.gui, motion.loop(e.name), e.start())
		e.state = want
		if want == "play" then
			e.tween:Play()
		else
			e.tween:Pause()
		end
	end
	local function tick()
		if not alive then
			return
		end
		for i = #entries, 1, -1 do
			local e = entries[i]
			if e.gui.Parent == nil then -- the HUD was rebuilt: forget the old piece
				stop(e)
				table.remove(entries, i)
			else
				check(e)
			end
		end
		d.delay(IdleMotion.CHECK, tick)
	end

	local idle = {}
	function idle.add(entry: any)
		table.insert(entries, entry)
	end
	function idle.sway(gui: any)
		local size = d.loops.sway.size
		idle.add({
			gui = gui,
			name = "sway",
			start = function()
				gui.Rotation = -size
				return { Rotation = size }
			end,
			rest = function()
				gui.Rotation = 0
			end,
		})
	end
	function idle.destroy()
		alive = false
		for _, e in entries do
			stop(e)
		end
		table.clear(entries)
	end
	d.delay(IdleMotion.CHECK, tick)
	return table.freeze(idle)
end

return table.freeze(IdleMotion)
