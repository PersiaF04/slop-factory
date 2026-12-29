--!strict
-- DiveReplay (#1756 V3, #1842): the landing strip — grade from `DiveCourse.landing`,
-- score count-up, `DiveCourse.stars`, and on a miss or a too-fast landing a "Watch" chip
-- replays the position buffer as a dotted trail over DiveMap's top-down view.

local DiveReplay = {}

DiveReplay.TEXT = table.freeze({
	bullseye = "Bullseye!",
	on = "On the pad",
	miss = "Missed the island",
	score = "%d",
	watch = "Watch",
})
DiveReplay.STEPS = 10 -- the score count-up's steps

function DiveReplay.new(d: any)
	local rbx, Theme, S, text = d.rbx, d.theme, d.S, DiveReplay.TEXT
	local t, UDim2, Vector2 = Theme.base, rbx.UDim2, rbx.Vector2 -- device-check: ignore (art inside the slot)
	local function hex(k: string): any
		return rbx.Color3.fromHex(t[k])
	end
	local function new(class: string, props: { [string]: any }, parent: any): any
		local o = rbx.Instance.new(class)
		for k, v in props do
			o[k] = v
		end
		o.Parent = parent
		return o
	end
	local function label(class: string, parent: any, props: { [string]: any }, role: string?): any
		local l = new(class, props, parent)
		l.BackgroundTransparency = props.BackgroundTransparency or 1
		l.TextStrokeTransparency, l.TextColor3 = 1, props.TextColor3 or hex("ink")
		l.FontFace = Theme.font(role or "label", rbx.Font, rbx.Enum)
		l.TextSize = Theme.size(role or "label", d.phone)
		new("UITextSizeConstraint", { MinTextSize = 14 }, l)
		return l
	end

	local strip = new("Frame", {
		Name = "DiveReplay",
		Visible = false,
		BackgroundColor3 = hex("paper"),
		BackgroundTransparency = 0,
	})
	d.fit(strip, d.slots.diveReplay)
	strip.Parent = d.layer("Game")
	new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, strip)
	local grade = label("TextLabel", strip, {
		Name = "Grade",
		Size = UDim2.fromScale(0.4, 0.4),
		Position = UDim2.fromScale(0.03, 0.06), -- device-check: ignore (rows inside the slot strip)
		TextXAlignment = rbx.Enum.TextXAlignment.Left,
	}, "heading")
	local stars = label("TextLabel", strip, {
		Name = "Stars",
		Size = UDim2.fromScale(0.24, 0.4),
		Position = UDim2.fromScale(0.42, 0.06), -- device-check: ignore (rows inside the slot strip)
	})
	local score = label("TextLabel", strip, {
		Name = "Score",
		Size = UDim2.fromScale(0.3, 0.4),
		Position = UDim2.fromScale(0.68, 0.06), -- device-check: ignore (rows inside the slot strip)
	}, "number")
	local watch = label("TextButton", strip, {
		Name = "Watch",
		Visible = false,
		Size = UDim2.fromScale(0.26, 0.34),
		Position = UDim2.fromScale(0.68, 0.58), -- device-check: ignore (the chip inside the strip)
		Text = text.watch,
		AutoButtonColor = false,
		BackgroundColor3 = hex("skyDeep"),
		BackgroundTransparency = 0,
		TextColor3 = hex("chalk"),
	})
	new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, watch)
	local floor = rbx.Instance.new("UISizeConstraint")
	floor.MinSize, floor.Parent = Vector2.new(44, 44), watch
	local map = d.map(rbx, Theme, strip) -- DiveMap.build

	local api = {}
	function api.hide()
		strip.Visible = false
		map.hide()
	end
	-- After touchdown: grade, stars, a score count-up, and Watch only on miss or too-fast.
	function api.result(o: {
		dist: number,
		radius: number,
		score: number,
		best: number,
		fast: boolean?,
	})
		local g = S.landing(o.dist, o.radius)
		grade.Text = text[g] or text.miss
		strip.Visible = true
		local lit = S.stars(o.score, o.best)
		stars.Text = string.rep("★", lit) .. string.rep("☆", 3 - lit)
		stars.TextColor3 = hex("premium")
		for k = 1, DiveReplay.STEPS do -- the count-up rides the injected scheduler
			d.delay(0.06 * k, function()
				score.Text = string.format(text.score, math.floor(o.score * k / DiveReplay.STEPS))
			end)
		end
		watch.Visible = g == "miss" or o.fast == true
	end
	function api.watch() -- the replay: the buffer draws as a trail centred on the island
		map.draw(d.samples(), d.pad)
	end
	watch.Activated:Connect(api.watch)
	return api
end

return DiveReplay
