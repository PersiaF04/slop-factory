--!strict
-- RebirthFold card (#1145, change 14 of #1131): on the #1133 Transition layer, the paper halves
-- (client/ui/RebirthSheet) fold shut while the server's reset lands behind them, the stamp
-- slams the new multiplier with a small camera punch, then the sheet unfolds, all inside ONE
-- fixed-size CanvasGroup leased from env.fx (or straight on the layer when none is free).
-- Tap, Return or B skips; gated motion holds the closed sheet still. Display only.
--   card.play(RebirthFold.plan({ ... }), bindSkip)     -- a newer play retargets the card
local RebirthSheet = require("./RebirthSheet")

local RebirthFoldCard = {}

export type Env = {
	rbx: any, -- Instance/UDim2/UDim/Vector2/Color3/ColorSequence(Keypoint)/Font/Enum
	motion: any, -- env.motion
	fx: any, -- env.fx: the CanvasGroup lease
	camera: any?, -- env.camera (CameraFx): the stamp's punch
	delay: (number, () -> ()) -> (), -- task.delay
	connect: (button: any, fn: () -> ()) -> (), -- button.Activated:Connect (a spec fakes it)
}

function RebirthFoldCard.new(env: Env, o: { theme: any, rules: any, phone: boolean?, tokens: any? })
	local rbx, motion, rules = env.rbx, env.motion, o.rules
	local UDim2, s = rbx.UDim2, RebirthSheet.build(rbx, o.theme, o)
	local root, sheet, face, stamp, line, perk = s.root, s.sheet, s.face, s.stamp, s.line, s.perk

	local gen, group, unbind = 0, nil :: any, nil :: (() -> ())?
	local card = { root = root }
	local function at(seconds: number, fn: () -> ()) -- a beat that a newer play or skip cancels
		local mine = gen
		env.delay(seconds, function()
			if gen == mine then
				fn()
			end
		end)
	end
	function card.skip()
		gen += 1
		root.Visible, sheet.Parent = false, root
		if group then
			env.fx.release(group)
			group = nil
		end
		if unbind then
			unbind()
			unbind = nil
		end
	end
	local function fold(height: number, preset: string) -- both halves; Motion snaps when gated
		motion.tween(s.top, preset, { Size = UDim2.fromScale(1, height) })
		motion.tween(s.bottom, preset, { Size = UDim2.fromScale(1, height) })
	end

	-- Fold shut, stamp, line, unfold; gated: the closed sheet held still, then lifted.
	function card.play(plan: any, bindSkip: ((() -> ()) -> () -> ())?)
		card.skip() -- a newer rebirth restarts the card on the newest count
		s.kicker.Text, s.number.Text, line.Text = plan.kicker, plan.stamp, plan.line
		perk.Text, perk.Visible = plan.perk or "", plan.perk ~= nil
		local live, B = motion.enabled(), rules.BEATS
		group = env.fx.lease("canvasGroup")
		if group then
			group.Name, group.BackgroundTransparency = "RebirthFoldGroup", 1
			group.Size, group.GroupTransparency = UDim2.fromScale(1, 1), 0
			group.Parent, sheet.Parent = root, group
		end
		s.top.Size, s.bottom.Size = UDim2.fromScale(1, 0), UDim2.fromScale(1, 0)
		face.Visible, s.crease.BackgroundTransparency = not live, if live then 1 else 0
		line.Visible = not live -- live, it lands after the stamp
		motion.scaleOf(stamp).Scale, stamp.Rotation = 1, rules.TILT
		root.Visible = true
		unbind = bindSkip and bindSkip(card.skip)
		fold(0.5, "fold") -- gated, it lands shut at once and holds still
		if not live then
			at(rules.STILL_HOLD, card.skip)
			return
		end
		at(B.stamp, function()
			s.crease.BackgroundTransparency, face.Visible = 0, true
			motion.scale(stamp, "stamp") -- 1.8 -> 1, landing askew
			if env.camera then
				env.camera.punch(rules.PUNCH)
			end
		end)
		at(B.line, function()
			line.Visible = true
			motion.scale(line, "pulse")
		end)
		at(B.unfold, function()
			fold(0, "unfold")
			if group then
				motion.tween(group, "unfold", { GroupTransparency = 1 })
			else
				face.Visible = false -- no group to fade it: never float it over the world
			end
		end)
		at(B.done, card.skip)
	end

	env.connect(root, card.skip)
	return card
end

return table.freeze(RebirthFoldCard)
