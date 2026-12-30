--!strict
-- RebirthHold (#1756, the rebirth panel's phone pass): the buy row confirms by HOLD seconds of
-- held input, never a tap — short of the cost a press starts nothing and the row's own need-
-- more cue still answers. The ring is ComboRing's art, filled by one tweened NumberValue a
-- release cancels; a full ring fires confirm() once: intent only, the server decides. Gated
-- motion lands the ring whole at once: the hold is the commit, not juice.

local ComboRing = require("./ComboRing")

local RebirthHold = {}
RebirthHold.HOLD = 1 -- seconds of held input that confirm
RebirthHold.SETTLE = 0.4 -- the spent ring's seconds before it drains

export type Env = { rbx: any, tweens: any, motion: any, delay: (number, () -> ()) -> () }

-- o: button takes the input and mounts the ring; meter is ComboMeter (its ring's angles);
-- armed is the cost bar's live affordable state; confirm sends the Rebirth intent.
function RebirthHold.new(
	env: Env,
	o: {
		button: any,
		theme: any,
		meter: any,
		armed: () -> boolean,
		confirm: () -> (),
	}
)
	local ring = ComboRing.new(env, { parent = o.button, theme = o.theme, rules = o.meter })
	local clock = env.rbx.Instance.new("NumberValue") -- drives the ring's fill 0 -> 1
	clock.Changed:Connect(function(v: number)
		ring.fill(v)
	end)
	clock.Parent = ring.frame
	local gen, fillTween = 0, nil :: any
	local hold = { ring = ring }

	function hold.up() -- a release or a newer press resets the hold
		gen += 1 -- cancels the pending confirm
		if fillTween then
			fillTween:Cancel()
			fillTween = nil
		end
		clock.Value = 0 -- its Changed drains the ring
		ring.fill(0)
	end

	function hold.down()
		if not o.armed() then
			return -- short of the cost: the row's own need-more cue answers
		end
		hold.up()
		local mine = gen
		if env.motion.enabled() then
			fillTween = env.tweens:Create(
				clock,
				env.rbx.TweenInfo.new(RebirthHold.HOLD, env.rbx.Enum.EasingStyle.Linear),
				{ Value = 1 }
			)
			fillTween:Play()
		else
			ring.fill(1) -- gated: the confirm indicator lands whole at once
		end
		env.delay(RebirthHold.HOLD, function()
			if gen ~= mine then
				return -- released or restarted first
			end
			fillTween = nil -- it already completed; keep the full ring shown
			ring.fill(1)
			o.confirm()
			env.delay(RebirthHold.SETTLE, function()
				if gen == mine then
					clock.Value = 0
					ring.fill(0) -- the spent ring drains
				end
			end)
		end)
	end

	-- Touch, a mouse press and a selected gamepad's A hold through the button's own
	-- signals; sliding off while held lets go (GustView's pull does the same).
	local function wants(input: any): boolean
		return input == nil -- MouseLeave carries none
			or input.UserInputType == env.rbx.Enum.UserInputType.Touch
			or input.UserInputType == env.rbx.Enum.UserInputType.MouseButton1
			or input.KeyCode == env.rbx.Enum.KeyCode.ButtonA
	end
	for _, bind in
		{
			{ o.button.InputBegan, hold.down },
			{ o.button.InputEnded, hold.up },
			{ o.button.MouseLeave, hold.up },
		}
	do
		bind[1]:Connect(function(input: any)
			if wants(input) then
				bind[2]()
			end
		end)
	end
	return hold
end

return table.freeze(RebirthHold)
