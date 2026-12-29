--!strict
-- CutsceneBars (#1216): a cutscene's letterbox, made once and reused for every beat. Two ink
-- bars at the top and bottom of a full-bleed layer, the beat's caption centred in the bottom
-- one, and the race's Skip chip (a 44 pt tap over a 30 px ink chip) at its right, kept clear
-- of a landscape notch.
--
--   local bars = CutsceneBars.new(env, layers.get("Transition"))
--   bars.show(true); bars.place(notch)       -- px the safe area stops short of the right edge
--   bars.set(0.12, "The keep descends!")     -- each bar's share of the screen, the caption
--   bars.skip.Activated:Connect(...)

local CutsceneBars = {}

CutsceneBars.SKIP = table.freeze({ margin = 16 }) -- px between Skip and the screen's right edge
CutsceneBars.CAPTION = 0.62 -- of the bar's width, clear of the Skip button on a 390 px phone

export type Env = {
	rbx: any, -- Instance, UDim, UDim2, Vector2, Color3, Font, Enum
	theme: any, -- shared/Theme
	text: { skip: string }, -- shared/Cutscene.TEXT
	phone: boolean, -- Device.read().smallScreen
}

function CutsceneBars.new(env: Env, layer: any)
	local rbx, Theme, phone = env.rbx, env.theme, env.phone
	local UDim2, Vector2 = rbx.UDim2, rbx.Vector2 -- device-check: ignore (the gate reads `UDim2.`)
	local ink = rbx.Color3.fromHex(Theme.base.ink)
	local function make(class: string, parent: any): any
		local inst = rbx.Instance.new(class)
		inst.Parent = parent
		return inst
	end
	local bars = {}
	for i, y in { 0, 1 } do
		local bar = make("Frame", layer)
		bar.AnchorPoint = Vector2.new(0, y)
		bar.Position = UDim2.fromScale(0, y) -- device-check: ignore (full-bleed letterbox edge)
		bar.Size, bar.BorderSizePixel = UDim2.fromScale(1, 0), 0
		bar.BackgroundColor3, bar.Visible, bar.ZIndex = ink, false, 10
		bars[i] = bar
	end
	local caption = make("TextLabel", bars[2])
	caption.AnchorPoint = Vector2.new(0.5, 0.5)
	caption.Position = UDim2.fromScale(0.5, 0.5) -- device-check: ignore (centred in its bar)
	caption.Size = UDim2.fromScale(CutsceneBars.CAPTION, 0.8)
	caption.BackgroundTransparency, caption.TextWrapped, caption.Text = 1, true, ""
	caption.TextColor3 = rbx.Color3.fromHex(Theme.textOn(Theme.base, "ink"))
	caption.FontFace = Theme.font("heading", rbx.Font, rbx.Enum)
	caption.TextSize, caption.ZIndex = Theme.size("heading", phone), 11
	make("UITextSizeConstraint", caption).MinTextSize = 14 -- never below 14 on a phone

	local s = CutsceneBars.SKIP
	-- RaceTutor's chip shape: a transparent 44 px hit pad with a 30 px chip in it. The
	-- letterbox bars are ink, so the chip is a chalk face with an ink rim and label --
	-- an ink fill vanishes against the bar and reads as outline-only (#1569).
	local skip = make("TextButton", bars[2])
	skip.AnchorPoint, skip.ZIndex = Vector2.new(1, 0.5), 11
	skip.Size = UDim2.new(0.12, 0, 0, 44) -- an eighth of the bar, 44 px tall
	skip.BackgroundTransparency = 1
	make("UISizeConstraint", skip).MinSize = Vector2.new(96, 44) -- the touch floor
	local chip = make("Frame", skip)
	chip.AnchorPoint = Vector2.new(0.5, 0.5)
	chip.Position = UDim2.fromScale(0.5, 0.5) -- device-check: ignore (centred inside the Skip hit pad)
	chip.Size = UDim2.new(1, 0, 0, 30)
	chip.BackgroundColor3 = rbx.Color3.fromHex(Theme.base.chalk)
	make("UICorner", chip).CornerRadius = rbx.UDim.new(0, Theme.radius.small)
	local stroke = make("UIStroke", chip)
	stroke.Color = ink
	stroke.Thickness = Theme.stroke.regular
	local tag = make("TextLabel", chip)
	tag.BackgroundTransparency = 1
	tag.Size = UDim2.fromScale(1, 1)
	tag.Text, tag.TextSize = env.text.skip, 14 -- the chip's own px size, like RaceTutor's
	tag.TextColor3 = ink
	tag.FontFace = Theme.font("label", rbx.Font, rbx.Enum)

	local out = { skip = skip, caption = caption, bars = bars }
	function out.show(on: boolean)
		for _, bar in bars do
			bar.Visible = on
		end
	end
	-- Keep Skip `notch` px further in from the right edge (a landscape phone's cutout).
	function out.place(notch: number)
		local x = -s.margin - math.max(notch, 0)
		skip.Position = UDim2.new(1, x, 0.5, 0) -- device-check: ignore (in its bar, notch-clear)
	end
	function out.set(size: number, text: string?)
		for _, bar in bars do
			bar.Size = UDim2.fromScale(1, size)
		end
		caption.Text, caption.Visible = text or "", text ~= nil
	end
	out.place(0)
	return out
end

return CutsceneBars
