--!strict
-- The Patchwork raid's party list (#1189, #1175): the top damage dealers as a 2x2 grid of
-- paper chips ("#1 Name · 42") in RaidBar's strip, yours in sky blue, and your own rank in the
-- last chip when you are below the top three. Four pooled chips, built once; a sync only
-- retextures them. Ranks and damage come from the server's RaidSync (server/Raid).
--   local party = RaidParty.mount(d, bar.party) -- rbx, Theme, tokens, Hud, phone
--   party.set(state)
local RaidParty = {}

function RaidParty.mount(d: any, parent: any)
	local rbx, Theme, tokens, Hud = d.rbx, d.Theme, d.tokens, d.Hud
	local UDim2, hex = rbx.UDim2, rbx.Color3.fromHex
	local function new(class: string, props: { [string]: any }, at: any): any
		local inst = rbx.Instance.new(class)
		for k, v in props do
			inst[k] = v
		end
		inst.Parent = at
		return inst
	end
	new("UIGridLayout", {
		CellSize = UDim2.new(0.5, -4, 0.5, -3),
		CellPadding = UDim2.fromOffset(8, 6),
		SortOrder = rbx.Enum.SortOrder.LayoutOrder,
	}, parent)
	local chips = {}
	for i = 1, Hud.PARTY do
		local chip = new("Frame", { Name = `Chip{i}`, LayoutOrder = i, Visible = false }, parent)
		new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, chip)
		local edge = new("UIStroke", { Color = hex(tokens.ink), Thickness = 0 }, chip)
		chips[i] = {
			frame = chip,
			edge = edge,
			line = new("TextLabel", {
				Size = UDim2.new(1, -10, 1, 0),
				Position = UDim2.fromOffset(5, 0), -- device-check: ignore (inset inside a chip)
				BackgroundTransparency = 1,
				FontFace = Theme.font("body", rbx.Font, rbx.Enum),
				TextSize = Theme.size("body", d.phone),
				TextXAlignment = rbx.Enum.TextXAlignment.Left,
				TextTruncate = rbx.Enum.TextTruncate.AtEnd, -- a long display name never spills
			}, chip),
		}
	end

	local party = {}
	function party.set(state: any)
		local rows = Hud.party(state and state.party, state and state.me)
		for i, c in chips do
			local row = rows[i]
			c.frame.Visible = row ~= nil
			if row then
				local surface = if row.me then "sky" else "kraft"
				c.line.Text = string.format(Hud.TEXT.row, row.rank, row.name, row.taps)
				c.line.TextColor3 = hex(Theme.textOn(tokens, surface))
				c.frame.BackgroundColor3 = hex(tokens[surface])
				c.edge.Thickness = if row.me then Theme.stroke.regular else Theme.stroke.hairline
			end
		end
	end
	return party
end

return RaidParty
