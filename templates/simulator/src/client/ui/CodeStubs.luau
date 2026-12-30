--!strict
-- CodeStubs: the Codes panel's redeemed list, a "Redeemed" strip of paper stubs, one per code
-- the server paid this session, newest first, deduped. The server keeps the record; the strip
-- only remembers what it already answered, so a re-opened panel does not refill it. Hidden
-- until the first paid code, keeping the card short on a phone. CodesMount slots it between
-- the ticket and the group card and feeds it through the ticket's `redeemed` callback.
--
--   local stubs = CodeStubs.new(env, { desk = CodeDesk })
--   stubs.frame.Parent = list; stubs.add("KITE-DAY2025")
local PaperKit = require("./PaperKit")

local CodeStubs = {}

CodeStubs.HEIGHT = 44 -- the strip's fixed height: one stub tall, so short lists never jump

-- env: rbx, theme and phone, as init.client's env carries them. `desk` is shared/CodeDesk.
function CodeStubs.new(env: any, o: { desk: any })
	local r, theme = env.rbx, env.theme
	local K, UDim2 = theme.base, r.UDim2
	local k = PaperKit.new({ rbx = r, theme = theme, phone = env.phone })
	local frame = k.box(nil, K.paper, theme.radius.large, theme.stroke.regular)
	frame.Name, frame.Visible = "CodeStubs", false
	frame.Size = UDim2.new(1, 0, 0, CodeStubs.HEIGHT)
	local title = k.label(frame, "label", theme.textOn(K, "paper"))
	title.Name, title.Text, title.Size = "Title", o.desk.TEXT.redeemed, UDim2.fromScale(0.28, 1)
	title.TextXAlignment = r.Enum.TextXAlignment.Left
	k.at(title, 0, 0.5, 0.06, 0, 0.5, 0)
	local row = r.Instance.new("Frame")
	row.Name, row.BackgroundTransparency = "Row", 1
	row.Size = UDim2.fromScale(0.66, 1)
	k.at(row, 1, 0, 0.96, 0, 0, 0)
	row.Parent = frame
	local lay = r.Instance.new("UIListLayout")
	lay.FillDirection = r.Enum.FillDirection.Horizontal
	lay.SortOrder, lay.Padding = r.Enum.SortOrder.LayoutOrder, r.UDim.new(0, 6)
	lay.HorizontalAlignment = r.Enum.HorizontalAlignment.Right
	lay.VerticalAlignment, lay.Parent = r.Enum.VerticalAlignment.Center, row
	local seen: { [string]: boolean } = {}
	local n = 0
	-- A paid code earns one stub, sized to its text; a repeat never doubles it.
	local function add(code: string)
		if seen[code] then
			return
		end
		seen[code], n = true, n + 1
		local chip = k.label(row, "body", theme.textOn(K, "kraft"))
		chip.Name, chip.Text, chip.LayoutOrder = `Stub{n}`, code, -n -- newest first
		chip.BackgroundTransparency, chip.BackgroundColor3 = 0, k.hex(K.kraft)
		chip.AutomaticSize, chip.Size = r.Enum.AutomaticSize.X, UDim2.fromScale(0, 0.6)
		k.corner(chip, theme.radius.small)
		local pad = r.Instance.new("UIPadding")
		pad.PaddingLeft, pad.PaddingRight = r.UDim.new(0, 8), r.UDim.new(0, 8)
		pad.Parent = chip
		frame.Visible = true
	end
	return { frame = frame, add = add }
end

return table.freeze(CodeStubs)
