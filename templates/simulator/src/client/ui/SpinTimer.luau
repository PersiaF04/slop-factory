--!strict
-- The free-spin timer (#1182, part of the #1175 UI upgrade): a slim strip along the bottom of
-- the Spin button that fills toward the next free spin from the server's SpinLeft
-- (shared/Roulette.progress), turns green and pulses once when the spin is ready, and hides
-- when today's free spins are spent. It reads the server's number; it never runs a clock.
--
--   local timer = SpinTimer.mount(deps, spinButton)
--   timer(player:GetAttribute("SpinLeft"))        -- on every SpinLeft change
local SpinTimer = {}

function SpinTimer.mount(d: any, button: any): (number?) -> ()
	local rbx, tokens = d.rbx, d.tokens
	local UDim2 = rbx.UDim2
	local function new(class: string, props: { [string]: any }, parent: any): any
		local inst = rbx.Instance.new(class)
		for k, v in props do
			inst[k] = v
		end
		local round = rbx.Instance.new("UICorner") -- a pill end on the strip and its fill
		round.CornerRadius, round.Parent = rbx.UDim.new(0.5, 0), inst
		inst.Parent = parent
		return inst
	end
	local track = new("Frame", {
		Name = "SpinTimer",
		Size = UDim2.new(1, -20, 0, 6),
		AnchorPoint = rbx.Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -5), -- device-check: ignore (inside the Spin button's bottom edge)
		BackgroundColor3 = rbx.Color3.fromHex(tokens.ink),
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = button.ZIndex + 1,
	}, button)
	local fill = new("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = rbx.Color3.fromHex(tokens.premium),
		BorderSizePixel = 0,
		ZIndex = button.ZIndex + 2,
	}, track)
	local fillTo = d.motion.spring(0, function(x: number)
		fill.Size = UDim2.fromScale(math.clamp(x, 0, 1), 1)
	end)
	local peak: number?, last: number? = nil, nil
	return function(left: number?)
		local f
		f, peak = d.Roulette.progress(left, peak)
		track.Visible = f ~= nil
		if f then
			fillTo.set(f)
			fill.BackgroundColor3 =
				rbx.Color3.fromHex(if f >= 1 then tokens.buy else tokens.premium)
		end
		if f == 1 and last ~= nil and last < 1 then
			d.motion.scale(track, "pulse") -- the free spin just came in
		end
		last = f
	end
end

return SpinTimer
