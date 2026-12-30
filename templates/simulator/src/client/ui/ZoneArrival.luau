--!strict
-- Zone arrival banner (#1756): the first entry into a zone plays a big name card mid-screen —
-- the zone's spec name over a "New sky discovered" line — once per save (the server keeps
-- zoneVisits and fires ZoneArrival). It scale-opens through env.motion, holds and closes;
-- reduced motion snaps the tweens but still holds the card to be read. A token owns the card
-- so a travel during the hold shows only the latest zone.
local Slots = if game
	then require(game:GetService("ReplicatedStorage").Simulator.Slots)
	else require("../../shared/Slots")
local Rules = if game
	then require(game:GetService("ReplicatedStorage").Simulator.Rules)
	else require("../../shared/Rules")

local ZoneArrival = {}

ZoneArrival.ZOOM = 1.4 -- the name runs larger than the strip card's heading
ZoneArrival.HOLD = 2.2 -- seconds the card stays readable

export type Env = {
	motion: any,
	layer: any, -- the Transition ScreenGui
	place: ((gui: any) -> ())?, -- Fit.apply(gui, Slots.zoneArrival); default below
	tokens: any, -- shared/Theme
	text: { zoneArrival: string }?, -- Rules.HUD_TEXT; default below
	phone: () -> boolean,
	delay: (seconds: number, fn: () -> ()) -> (), -- task.delay
	rbx: any, -- Instance, UDim2, Color3, Vector2, Enum, Font
}

function ZoneArrival.new(env: Env)
	local rbx, tokens = env.rbx, env.tokens
	local UDim2, Vector2, Enum = rbx.UDim2, rbx.Vector2, rbx.Enum
	local function new(class: string, props: { [string]: any }, parent: any): any
		local i = rbx.Instance.new(class)
		for k, v in props do
			i[k] = v
		end
		i.Parent = parent
		return i
	end
	local holder = new(
		"Frame",
		{ Name = "ZoneArrival", BackgroundTransparency = 1, Visible = false },
		env.layer
	)
	local slot = Slots.zoneArrival;
	(env.place or function(gui: any) -- the slot's own numbers, as Fit.apply lays them out
		gui.Size = UDim2.fromScale(slot.size[1], slot.size[2])
		gui.Position = UDim2.fromScale(slot.pos[1], slot.pos[2]) -- device-check: ignore (a slot's own position)
		gui.AnchorPoint = Vector2.new(slot.anchor[1], slot.anchor[2])
	end)(holder)
	local paper = rbx.Color3.fromHex(tokens.base.paper)
	local ink = rbx.Color3.fromHex(tokens.textOn(tokens.base, "paper"))
	local face =
		new("Frame", { Name = "Face", Size = UDim2.fromScale(1, 1), BorderSizePixel = 0 }, holder)
	face.BackgroundColor3 = paper
	new("UIStroke", { Color = ink, Thickness = tokens.stroke.bold }, face)
	new("UICorner", { CornerRadius = rbx.UDim.new(0, tokens.radius.large) }, face)
	new("UIListLayout", {
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, face)
	local function line(role: string, order: number): any
		return new("TextLabel", {
			Name = role,
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(0.84, 0), -- side margins clear a landscape notch
			AutomaticSize = Enum.AutomaticSize.Y,
			FontFace = tokens.font(role, rbx.Font, Enum),
			TextColor3 = ink,
			TextWrapped = true,
			LayoutOrder = order,
		}, face)
	end
	local title, sub = line("heading", 1), line("label", 2)

	local token = 0 -- the show that owns the card; 0 while idle
	local a = {}
	function a.show(name: string)
		token += 1
		local mine = token
		local phone = env.phone()
		title.TextSize, sub.TextSize =
			math.floor(tokens.size("heading", phone) * ZoneArrival.ZOOM + 0.5),
			tokens.size("label", phone)
		title.Text, sub.Text = name, (env.text or Rules.HUD_TEXT).zoneArrival
		holder.Visible = true
		env.motion.open(face) -- scale-in; snaps to 1 when gated
		env.delay(ZoneArrival.HOLD, function()
			if mine ~= token then
				return -- a newer arrival owns the card
			end
			env.motion.close(face, function()
				if mine == token then
					token = 0
					holder.Visible = false
				end
			end)
		end)
	end
	a.card, a.face = holder, face
	return table.freeze(a)
end

return table.freeze(ZoneArrival)
