--!strict
-- IdleMotion (#1144): the HUD's quiet idle motion. A hanging sail sways, the gift bobs and a
-- light band sweeps the one primary button every few seconds. Each piece is ONE Motion.IDLE
-- tween that the engine repeats (no per-frame Lua). A check every CHECK seconds pauses it while
-- the piece is hidden, and stops it back at rest under reduced motion or Effects: Lite. Display only: nothing here touches what the server grants.
--
--   local idle = IdleMotion.new(deps)
--   idle.sway(questLine); idle.bob(giftIcon); idle.shine(trainButton)

local IdleMotion = {}

IdleMotion.CHECK = 0.5 -- seconds between the shown / gate checks
-- The shine band's transparency across the button: clear, a soft chalk peak mid-way, clear.
IdleMotion.BAND = table.freeze({ { 0, 1 }, { 0.38, 1 }, { 0.5, 0.6 }, { 0.62, 1 }, { 1, 1 } })
IdleMotion.TILT = 20 -- degrees the band leans

export type Deps = {
	rbx: any, -- Instance, UDim2, Vector2, Color3, NumberSequence, NumberSequenceKeypoint
	theme: any, -- shared/Theme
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
	local r, motion = d.rbx, d.motion
	local UDim2 = r.UDim2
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
			if e.gui.Parent == nil and not e.keep then -- the HUD was rebuilt: forget the old piece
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
	-- `keep`: a piece that is unparented and later re-homed (the goal line under Goal hints)
	-- only pauses while it is out, instead of being forgotten.
	function idle.sway(gui: any, keep: boolean?)
		local size = d.loops.sway.size
		idle.add({
			gui = gui,
			keep = keep,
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
	function idle.bob(gui: any)
		local base, lift = gui.Position, UDim2.fromOffset(0, -d.loops.bob.size) -- device-check: ignore (a 3 px float)
		idle.add({
			gui = gui,
			name = "bob",
			start = function()
				return { Position = base + lift }
			end,
			rest = function()
				gui.Position = base
			end,
		})
	end
	-- A chalk overlay in the button's own shape, never tappable; its UIGradient's Offset carries a
	-- soft band across and back off the edge, then the loop rests `gap` seconds.
	function idle.shine(button: any)
		local band = r.Instance.new("Frame")
		band.Name, band.Active, band.Visible = "Shine", false, false
		band.BackgroundColor3 = r.Color3.fromHex(d.theme.base.chalk)
		band.ZIndex = button.ZIndex + 1
		band.Size = UDim2.fromScale(1, 1)
		local corner = button:FindFirstChildOfClass("UICorner")
		if corner then
			corner:Clone().Parent = band
		end
		local grad, keys = r.Instance.new("UIGradient"), {}
		for i, k in IdleMotion.BAND do
			keys[i] = r.NumberSequenceKeypoint.new(k[1], k[2])
		end
		grad.Transparency, grad.Rotation = r.NumberSequence.new(keys), IdleMotion.TILT
		grad.Parent, band.Parent = band, button
		idle.add({
			gui = button,
			name = "shine",
			target = grad,
			start = function()
				band.Visible, grad.Offset = true, r.Vector2.new(-1, 0)
				return { Offset = r.Vector2.new(1, 0) }
			end,
			rest = function()
				band.Visible = false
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
