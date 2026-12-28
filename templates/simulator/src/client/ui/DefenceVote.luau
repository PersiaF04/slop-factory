--!strict
-- The run-start map vote (#1893 L5's client half): a bottom sheet, clear of the centre
-- box, with one tile per map on DefenceMaps.ORDER. Each tile names its board and shows
-- the live vote count as the server re-renders; a tap calls d.vote(id) and the pick
-- rides a premium stroke. `vote` is the dep the L5 wiring binds to the vote remote.
local DefenceVote = {}

DefenceVote.TEXT = table.freeze({
	title = "Vote the board",
	clock = "0:%02d",
})

function DefenceVote.mount(d: any)
	local rbx, Theme, tokens = d.rbx, d.Theme, d.tokens
	local UDim2, Vector2, hex = rbx.UDim2, rbx.Vector2, rbx.Color3.fromHex
	local function new(class: string, props: { [string]: any }, parent: any): any
		local inst = rbx.Instance.new(class)
		for k, v in props do
			inst[k] = v
		end
		inst.Parent = parent
		return inst
	end
	local card -- the paper sheet the header and tiles sit in
	local function label(name: string, x: number, w: number, role: string, align: any?): any
		return new("TextLabel", {
			Name = name,
			Position = UDim2.fromScale(x, 0.05), -- device-check: ignore (a line inside the sheet)
			Size = UDim2.fromScale(w, 0.3),
			BackgroundTransparency = 1,
			FontFace = Theme.font(role, rbx.Font, rbx.Enum),
			TextSize = Theme.size(role, d.phone),
			TextColor3 = hex(Theme.textOn(tokens, "paper")),
			TextXAlignment = align or rbx.Enum.TextXAlignment.Left,
		}, card)
	end
	local host =
		new("Frame", { Name = "DefenceVote", BackgroundTransparency = 1, Visible = false }, d.layer)
	d.Fit.apply(host, d.slot)
	card = new("Frame", {
		Name = "Card",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = hex(tokens.paper),
	}, host)
	new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.card) }, card)
	new("UIStroke", { Color = hex(tokens.ink), Thickness = Theme.stroke.regular }, card)
	label("Title", 0.04, 0.6, "heading").Text = DefenceVote.TEXT.title
	local clock = label("Clock", 0.6, 0.36, "heading", rbx.Enum.TextXAlignment.Right)
	-- One tappable tile per map on ORDER: the board's name over its live vote count.
	local order, tiles = d.maps.ORDER, {}
	local gap, wide = 0.02, (1 - 0.02 * (#d.maps.ORDER + 1)) / #d.maps.ORDER
	for i, id in order do
		local b = new("TextButton", {
			Name = `Tile{id}`,
			AutoButtonColor = false,
			Position = UDim2.fromScale(gap + (i - 1) * (wide + gap), 0.42), -- device-check: ignore (a tile inside the sheet)
			Size = UDim2.fromScale(wide, 0.5),
			BackgroundColor3 = hex(tokens.kraft),
			Text = "",
		}, card)
		new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, b)
		new("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, b)
		new("TextLabel", {
			Name = "MapName",
			Position = UDim2.fromScale(0, 0.08), -- device-check: ignore (a line inside the tile)
			Size = UDim2.fromScale(1, 0.5),
			BackgroundTransparency = 1,
			FontFace = Theme.font("label", rbx.Font, rbx.Enum),
			TextSize = Theme.size("label", d.phone),
			TextColor3 = hex(Theme.textOn(tokens, "kraft")),
			Text = d.maps.MAPS[id].name,
		}, b)
		local count = new("TextLabel", {
			Name = "Count",
			Position = UDim2.fromScale(0, 0.55), -- device-check: ignore (a line inside the tile)
			Size = UDim2.fromScale(1, 0.4),
			BackgroundTransparency = 1,
			FontFace = Theme.font("heading", rbx.Font, rbx.Enum),
			TextSize = Theme.size("heading", d.phone),
			TextColor3 = hex(Theme.textOn(tokens, "kraft")),
			Text = "0",
		}, b)
		tiles[id] = { box = b, count = count }
		d.bind(b, function()
			d.vote(id)
		end)
	end

	local api = { root = host }
	function api.render(v: any) -- { votes = { [id]: n }, mine = id?, left = seconds? } | nil
		host.Visible = v ~= nil
		if v == nil then
			return
		end
		clock.Text = string.format(DefenceVote.TEXT.clock, v.left or 0)
		for id, t in tiles do
			t.count.Text = tostring(v.votes and v.votes[id] or 0)
			t.box.BackgroundColor3 = hex(if v.mine == id then tokens.premium else tokens.kraft)
		end
	end
	return api
end

return DefenceVote
