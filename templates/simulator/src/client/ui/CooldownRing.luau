--!strict
-- CooldownRing (#1199): a chalk sweep around an ability's medallion that drains the cooldown the
-- server set, clockwise from the top as shared/TrainPower.ring draws a fill: the left half
-- empties, then the right (shared/ThumbPad.legs). Each leg is one Linear engine tween, so no Lua
-- runs per frame; its seconds are the server's cooldown (game data, not a Motion timing). When
-- ready the ring goes and the medallion pops. Under reduced motion or Effects: Lite it holds
-- still until ready instead. Display only: the server decides when the ability works.
--
--   local ring = CooldownRing.attach(deps, medallion)
--   ring.start(remaining, length); ring.stop()

local CooldownRing = {}

CooldownRing.SIZE = 1.16 -- the ring's side as a share of its medallion's

export type Deps = {
	rbx: any, -- Instance/UDim2/UDim/Vector2/Color3/Enum/TweenInfo/NumberSequence(+Keypoint)
	motion: any, -- env.motion: enabled, scale
	theme: any, -- shared/Theme
	tweens: any, -- TweenService
	ring: (fill: number) -> (number, number), -- shared/TrainPower.ring
	pad: any, -- shared/ThumbPad
	delay: (seconds: number, fn: () -> ()) -> (),
}

function CooldownRing.attach(deps: Deps, host: any): any
	local rbx, T = deps.rbx, deps.theme
	local UDim2, band = rbx.UDim2, T.stroke.bold
	local ring = rbx.Instance.new("Frame")
	ring.Name, ring.BackgroundTransparency, ring.Visible = "CooldownRing", 1, false
	ring.AnchorPoint = rbx.Vector2.new(0.5, 0.5)
	ring.Size = UDim2.fromScale(CooldownRing.SIZE, CooldownRing.SIZE)
	ring.Position = UDim2.fromScale(0.5, 0.5) -- device-check: ignore (centred on the medallion)
	ring.Parent = host
	local key = rbx.NumberSequenceKeypoint
	local shown = rbx.NumberSequence.new({ -- one half of each gradient drawn, the other clear
		key.new(0, 0),
		key.new(0.5, 0),
		key.new(0.501, 1),
		key.new(1, 1),
	})
	local halves = {}
	for i, side in { { x = 0.5, at = 0 }, { x = 0, at = 1 } } do -- right half, then left
		local clip = rbx.Instance.new("Frame")
		clip.Name, clip.BackgroundTransparency, clip.ClipsDescendants = `Half{i}`, 1, true
		clip.Size, clip.Parent = UDim2.fromScale(0.5, 1), ring
		clip.Position = UDim2.fromScale(side.x, 0) -- device-check: ignore (ring art)
		local f = rbx.Instance.new("Frame")
		f.Name, f.BackgroundTransparency = "Band", 1
		f.AnchorPoint, f.Size = rbx.Vector2.new(0.5, 0.5), UDim2.new(2, -2 * band, 1, -2 * band)
		f.Position = UDim2.fromScale(side.at, 0.5) -- device-check: ignore (ring art)
		local corner, stroke = rbx.Instance.new("UICorner"), rbx.Instance.new("UIStroke")
		corner.CornerRadius, corner.Parent = rbx.UDim.new(1, 0), f
		stroke.Thickness, stroke.Color = band, rbx.Color3.fromHex(T.base.chalk)
		stroke.ApplyStrokeMode, stroke.Parent = rbx.Enum.ApplyStrokeMode.Border, f
		local sweep = rbx.Instance.new("UIGradient")
		sweep.Transparency, sweep.Parent = shown, stroke
		f.Parent, halves[i] = clip, sweep
	end

	local self, run, tween = {}, 0, nil :: any
	function self.stop()
		run += 1
		if tween then
			tween:Cancel()
			tween = nil
		end
		ring.Visible = false
	end
	local function leg(mine: number, gradient: any, goal: number, seconds: number, after: () -> ())
		if run ~= mine then
			return
		elseif seconds <= 0 then
			gradient.Rotation = goal
			return after()
		end
		local info = rbx.TweenInfo.new(seconds, rbx.Enum.EasingStyle.Linear)
		tween = deps.tweens:Create(gradient, info, { Rotation = goal })
		tween.Completed:Connect(function()
			if run == mine then
				after()
			end
		end)
		tween:Play()
	end
	-- `remaining` s of a `length` s cooldown are left: the ring drains from there to ready.
	function self.start(remaining: number, length: number)
		self.stop()
		local mine, left = run, deps.pad.left(0, length - remaining, length)
		if left <= 0 then
			return
		end
		halves[1].Rotation, halves[2].Rotation = deps.ring(left)
		ring.Visible = true
		local function ready()
			if run == mine then
				ring.Visible, tween = false, nil
				deps.motion.scale(host, "pulse")
			end
		end
		if not deps.motion.enabled() then
			return deps.delay(left * length, ready)
		end
		local first, second = deps.pad.legs(left, length)
		leg(mine, halves[2], 180, first, function()
			leg(mine, halves[1], 0, second, ready)
		end)
	end
	return self
end

return table.freeze(CooldownRing)
