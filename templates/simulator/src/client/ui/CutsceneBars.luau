--!strict
-- CutsceneBars (#1216): a cutscene's letterbox, made once and reused for every beat. Two ink
-- bars at the top and bottom of a full-bleed layer, the beat's caption centred in the bottom
-- one, and a paper Skip button (a 44 pt tap) at its right, kept clear of a landscape notch.
--
--   local bars = CutsceneBars.new(env, layers.get("Transition"))
--   bars.show(true); bars.place(notch)       -- px the safe area stops short of the right edge
--   bars.set(0.12, "The keep descends!")     -- each bar's share of the screen, the caption
--   bars.skip.Activated:Connect(...)

local CutsceneBars = {}

CutsceneBars.SKIP = table.freeze({ width = 112, phone = 88, height = 44, margin = 16 }) -- px
CutsceneBars.CAPTION = 0.62 -- of the bar's width, clear of the Skip button on a 390 px phone

export type Env = {
	rbx: any, -- Instance, UDim, UDim2, Vector2, Color3, Font, Enum
	theme: any, -- shared/Theme
	text: { skip: string }, -- shared/Cutscene.TEXT
	phone: boolean, -- Device.read().smallScreen
}

function CutsceneBars.new(env: Env, layer: any)
	local rbx, Theme, phone = env.rbx, env.theme, env.phone
	local ink = rbx.Color3.fromHex(Theme.base.ink)
	local function make(class: string, parent: any): any
		local inst = rbx.Instance.new(class)
		inst.Parent = parent
		return inst
	end
	local bars = {}
	for i, y in { 0, 1 } do
		local bar = make("Frame", layer)
		bar.AnchorPoint, bar.Position = rbx.Vector2.new(0, y), rbx.UDim2.fromScale(0, y)
		bar.Size, bar.BorderSizePixel = rbx.UDim2.fromScale(1, 0), 0
		bar.BackgroundColor3, bar.Visible, bar.ZIndex = ink, false, 10
		bars[i] = bar
	end
	local caption = make("TextLabel", bars[2])
	caption.AnchorPoint, caption.Position = rbx.Vector2.new(0.5, 0.5), rbx.UDim2.fromScale(0.5, 0.5)
	caption.Size = rbx.UDim2.fromScale(CutsceneBars.CAPTION, 0.8)
	caption.BackgroundTransparency, caption.TextWrapped, caption.Text = 1, true, ""
	caption.TextColor3 = rbx.Color3.fromHex(Theme.textOn(Theme.base, "ink"))
	caption.FontFace = Theme.font("heading", rbx.Font, rbx.Enum)
	caption.TextSize, caption.ZIndex = Theme.size("heading", phone), 11
	make("UITextSizeConstraint", caption).MinTextSize = 14 -- never below 14 on a phone

	local s = CutsceneBars.SKIP
	local skip = make("TextButton", bars[2])
	skip.AnchorPoint, skip.ZIndex = rbx.Vector2.new(1, 0.5), 11
	skip.Size = rbx.UDim2.fromOffset(if phone then s.phone else s.width, s.height)
	skip.Text, skip.AutoButtonColor = env.text.skip, true
	skip.BackgroundColor3 = rbx.Color3.fromHex(Theme.base.paper)
	skip.TextColor3 = rbx.Color3.fromHex(Theme.textOn(Theme.base, "paper"))
	skip.FontFace = Theme.font("label", rbx.Font, rbx.Enum)
	skip.TextSize = Theme.size("label", phone)
	make("UICorner", skip).CornerRadius = rbx.UDim.new(0, Theme.radius.small)
	local stroke = make("UIStroke", skip)
	stroke.Color, stroke.Thickness = ink, Theme.stroke.regular
	stroke.ApplyStrokeMode = rbx.Enum.ApplyStrokeMode.Border

	local out = { skip = skip, caption = caption, bars = bars }
	function out.show(on: boolean)
		for _, bar in bars do
			bar.Visible = on
		end
	end
	-- Keep Skip `notch` px further in from the right edge (a landscape phone's cutout).
	function out.place(notch: number)
		skip.Position = rbx.UDim2.new(1, -s.margin - math.max(notch, 0), 0.5, 0)
	end
	function out.set(size: number, text: string?)
		for _, bar in bars do
			bar.Size = rbx.UDim2.fromScale(1, size)
		end
		caption.Text, caption.Visible = text or "", text ~= nil
	end
	out.place(0)
	return out
end

return CutsceneBars
