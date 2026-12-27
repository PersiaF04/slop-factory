--!strict
-- AchievementLog (#1201, part of #1175): the Goals panel's log page. An "Achievements" heading
-- and an "n/m unlocked" count over one fixed-height paper row per feat: earned ones newest
-- first with their paper-cut medallion, then the locked ones on kraft with an empty inked spot
-- where the medallion will go and "Not yet" written out (never colour alone). The rows are
-- built on the first render (the panel's first open) and only restyled after; a feat earned
-- since the last render bumps its medallion. The SERVER's AchievementSync map decides it all.
--
--   local log = AchievementLog.new(env, { config = Config, rules = Achievements })
--   log.frame.Parent = goalsList; log.render(earnedMap)
local IconArt = require("./IconArt")

local AchievementLog = {}

AchievementLog.ROW = 72 -- px: every row the same height, so the panel scrolls rather than shrinks

export type Env = { rbx: any, motion: any, theme: any, phone: boolean?, tokens: any? }

function AchievementLog.new(env: Env, o: { config: any, rules: any })
	local rbx, Theme, rules = env.rbx, env.theme, o.rules
	local UDim2, t, Enum = rbx.UDim2, env.tokens or Theme.base, rbx.Enum
	local function new(class: string, parent: any, props: { [string]: any }): any
		local inst = rbx.Instance.new(class)
		for k, v in props do
			inst[k] = v
		end
		inst.Parent = parent
		return inst
	end
	local function list(parent: any, dir: string, gap: number)
		new("UIListLayout", parent, {
			FillDirection = Enum.FillDirection[dir],
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = rbx.UDim.new(0, gap),
			SortOrder = Enum.SortOrder.LayoutOrder,
		})
	end
	local function words(parent: any, name: string, role: string, order: number): any
		return new("TextLabel", parent, {
			Name = name,
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			FontFace = Theme.font(role, rbx.Font, Enum),
			TextSize = Theme.size(role, env.phone),
			TextColor3 = rbx.Color3.fromHex(Theme.textOn(t, "paper")),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			LayoutOrder = order,
		})
	end
	local frame = new("Frame", nil, { Name = "AchievementLog", BackgroundTransparency = 1 })
	frame.Size = UDim2.fromScale(1, 0)
	frame.AutomaticSize, frame.LayoutOrder = Enum.AutomaticSize.Y, 1 -- under the Goals board
	list(frame, "Vertical", 8)
	words(frame, "Heading", "heading", 0).Text = rules.TEXT.heading
	local count = words(frame, "Count", "label", 1)

	local rows: { [string]: any } = {}
	local function row(def: any): any
		local r = new("Frame", frame, { Name = def.id, BorderSizePixel = 0 })
		r.Size = UDim2.new(1, 0, 0, AchievementLog.ROW)
		new("UICorner", r, { CornerRadius = rbx.UDim.new(0, Theme.radius.small) })
		new("UIStroke", r, { Color = rbx.Color3.fromHex(t.ink), Thickness = Theme.stroke.hairline })
		new("UIPadding", r, { PaddingLeft = rbx.UDim.new(0, 8), PaddingRight = rbx.UDim.new(0, 8) })
		list(r, "Horizontal", 10)
		local slot =
			new("Frame", r, { BackgroundTransparency = 1, Size = UDim2.fromScale(0.8, 0.8) })
		new("UIAspectRatioConstraint", slot, {})
		local icon = IconArt.new(
			{ rbx = rbx, motion = env.motion, theme = Theme, tokens = t },
			rules.art(def.kind)
		)
		icon.frame.Size, icon.frame.Parent = UDim2.fromScale(1, 1), slot
		local spot = new(
			"Frame",
			slot,
			{ Name = "Spot", BackgroundTransparency = 1, Size = UDim2.fromScale(0.9, 0.9) }
		)
		spot.AnchorPoint, spot.Position = rbx.Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5) -- device-check: ignore (centred in its slot)
		new("UICorner", spot, { CornerRadius = rbx.UDim.new(1, 0) })
		new("UIStroke", spot, {
			Color = rbx.Color3.fromHex(t.ink),
			Thickness = Theme.stroke.regular,
			Transparency = 0.4,
		})
		local text = new(
			"Frame",
			r,
			{ BackgroundTransparency = 1, Size = UDim2.fromScale(0, 1), LayoutOrder = 1 }
		)
		new("UIFlexItem", text, { FlexMode = Enum.UIFlexMode.Fill })
		list(text, "Vertical", 0)
		words(text, "Title", "label", 0).Text = def.title
		words(text, "Text", "body", 1).Text = def.text
		local state = words(text, "State", "body", 2)
		state.Text = rules.TEXT.locked
		return { root = r, icon = icon, spot = spot, state = state, got = nil :: boolean? }
	end

	local log = { frame = frame }
	-- Restyle the rows from the server's id -> unix time map (rows built on the first call).
	function log.render(earned: { [string]: number })
		local entries, got = rules.log(o.config, earned)
		count.Text = string.format(rules.TEXT.count, got, #entries)
		for i, entry in entries do
			local r = rows[entry.def.id] or row(entry.def)
			rows[entry.def.id] = r
			local has = entry.at ~= nil
			r.root.LayoutOrder = 1 + i
			r.root.BackgroundColor3 =
				rbx.Color3.fromHex(if has then t.paper else Theme.mix(t.paper, t.kraft, 0.5))
			r.icon.frame.Visible, r.spot.Visible, r.state.Visible = has, not has, not has
			if has and r.got == false then
				r.icon.bump() -- earned since the last look
			end
			r.got = has
		end
	end
	return table.freeze(log)
end

return table.freeze(AchievementLog)
