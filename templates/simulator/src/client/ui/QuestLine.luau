--!strict
-- QuestLine (#1144): the always-visible quest line on the goal rail's slot: a paper strip reading
-- the goal on the left and its count on the right ("3.2K/5.0K", shared/QuestLine) over an accent
-- fill: gold near done or just finished, buy green in reach. `set` only writes props. Display only.

local QuestLine = {}

QuestLine.PAD = 10 -- px of paper either side of the text, and between the goal and its count

export type Deps = {
	rbx: any, -- Instance, UDim2, UDim, Color3, Enum, Font
	theme: any, -- shared/Theme
	rules: any, -- shared/QuestLine: count, ready
	text: any, -- Rules.GOAL_TEXT: count, short
	abbreviate: (number) -> string, -- Rules.abbreviate
	clock: () -> number, -- os.clock
	flash: number, -- seconds a finished goal stays lit (Motion.PRESET.rise.time)
	phone: boolean?,
}

function QuestLine.dress(d: Deps, frame: any): (any?, any?) -> ()
	local r, theme = d.rbx, d.theme
	local UDim2, UDim, Enum = r.UDim2, r.UDim, r.Enum
	local function hex(token: string): any
		return r.Color3.fromHex(theme.base[token])
	end
	local function inst(class: string, props: { [string]: any }, parent: any): any
		local x = r.Instance.new(class)
		for k, v in props do
			x[k] = v
		end
		x.Parent = parent
		return x
	end
	frame.BackgroundColor3, frame.BackgroundTransparency = hex("paper"), 0
	inst("UICorner", { CornerRadius = UDim.new(1, 0) }, frame)
	local rim = inst("UIStroke", { Color = hex("kraft"), Thickness = theme.stroke.regular }, frame)
	local fill = inst("Frame", { Name = "Fill", BorderSizePixel = 0 }, frame)
	fill.Size = UDim2.fromScale(0, 1)
	inst("UICorner", { CornerRadius = UDim.new(1, 0) }, fill)
	local row = inst("Frame", { Name = "Text", BackgroundTransparency = 1 }, frame)
	row.Size = UDim2.fromScale(1, 1)
	local pad = UDim.new(0, QuestLine.PAD)
	inst("UIPadding", { PaddingLeft = pad, PaddingRight = pad }, row)
	-- One row laid out by the engine: the count sizes to its text, the goal flexes into the rest
	-- and truncates there, so the two never overlap on a 390 px phone (no count: full width).
	inst("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = pad }, row)
	local function words(name: string, role: string, order: number): any
		local label = inst("TextLabel", {
			Name = name,
			LayoutOrder = order,
			BackgroundTransparency = 1,
			FontFace = theme.font(role, r.Font, Enum),
			TextSize = theme.size(role, d.phone),
			TextColor3 = hex("ink"),
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, row)
		label.Size = UDim2.fromScale(0, 1)
		return label
	end
	local goalText = words("Goal", "label", 1)
	goalText.TextXAlignment = Enum.TextXAlignment.Left
	inst("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill }, goalText)
	local countText = words("Count", "number", 2)
	countText.AutomaticSize = Enum.AutomaticSize.X
	local flashUntil = 0
	return function(slot: any?, goal: any?)
		frame.Visible = slot ~= nil
		if not slot then
			return
		end
		if slot.effect == "celebrate" then
			flashUntil = d.clock() + d.flash
		end
		local lit = slot.effect == "pulse" or d.clock() < flashUntil
		local ready = d.rules.ready(goal)
		local count = d.rules.count(goal, d.text, d.abbreviate)
		goalText.Text = slot.text -- one goal at a time, its count beside it (#722, #1144)
		countText.Visible = count ~= nil
		countText.Text = count or countText.Text
		fill.Size = UDim2.fromScale(slot.fill, 1)
		fill.BackgroundColor3 = hex(if ready then "buy" elseif lit then "premium" else "accent")
		rim.Color = hex(if lit or ready then "premium" else "kraft")
	end
end

return table.freeze(QuestLine)
