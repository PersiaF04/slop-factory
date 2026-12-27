--!strict
-- CritterPlate (#1192, part of #1175): one paper nameplate over a following critter. A cream
-- paper tag tilted on its string, with a rarity ribbon down its edge, the critter's name, the
-- rarity word in a deeper shade of the ribbon (so rarity never reads by colour alone), and a
-- round level seal on the rarity colour. A kraft knot under the tag ties it to the critter.
-- Plates are pooled by CritterPlates (client): `show` re-dresses one for another critter and
-- `fade` sets its distance fade, so nothing is built while the game runs.
--
--   local plate = CritterPlate.new(env)
--   plate.show({ name = "Puff Sprite", word = "Rare", hex = "#2457a6", level = 2 })
--   plate.gui.Adornee, plate.gui.Parent = petPlateAttachment, playerGui
--   plate.fade(0.4) -- 0 opaque .. 1 gone
local CritterPlate = {}

CritterPlate.SIZE = table.freeze({ w = 176, h = 58, phoneW = 150, phoneH = 52, knot = 10 })
-- What the distance fade turns down on each class the plate is drawn from.
CritterPlate.FADES = table.freeze({
	Frame = "BackgroundTransparency",
	TextLabel = "TextTransparency",
	UIStroke = "Transparency",
})
CritterPlate.TILT = -3 -- degrees: the tag hangs a little crooked on its string

export type Env = {
	rbx: any, -- Instance/UDim2/UDim/Vector2/Vector3/Color3/Enum/Font
	theme: any, -- shared/Theme
	phone: boolean?,
	levelText: string, -- CritterPlates.TEXT.level ("Lv %d")
	far: number, -- CritterPlates.TUNING.far: the plate's MaxDistance
}
export type Info = { name: string, word: string, hex: string, level: number }

function CritterPlate.new(env: Env)
	local rbx, Theme = env.rbx, env.theme
	local tokens = Theme.base
	local UDim2 = rbx.UDim2 -- device-check: ignore (world UI: px inside a BillboardGui)
	local Color3 = rbx.Color3
	local faders: { { node: any, prop: string, base: number } } = {}
	local function inst(class: string, props: { [string]: any }, parent: any): any
		local o = rbx.Instance.new(class)
		for k, v in props do
			o[k] = v
		end
		o.Parent = parent
		local prop = CritterPlate.FADES[class]
		if prop and o[prop] < 1 then -- a see-through node stays see-through
			table.insert(faders, { node = o, prop = prop, base = o[prop] })
		end
		return o
	end
	local function outline(parent: any, weight: string)
		inst("UIStroke", {
			Color = Color3.fromHex(tokens.ink),
			Thickness = Theme.stroke[weight],
			ApplyStrokeMode = rbx.Enum.ApplyStrokeMode.Border,
		}, parent)
	end
	local s = CritterPlate.SIZE
	local w, h = if env.phone then s.phoneW else s.w, if env.phone then s.phoneH else s.h
	local gui = rbx.Instance.new("BillboardGui")
	gui.Name, gui.Size = "CritterPlate", UDim2.fromOffset(w, h + s.knot) -- device-check: ignore (Billboard px)
	gui.LightInfluence, gui.AlwaysOnTop, gui.MaxDistance = 0, false, env.far
	gui.StudsOffsetWorldSpace, gui.ResetOnSpawn = rbx.Vector3.new(0, 0.6, 0), false
	local knot = inst("Frame", { -- the kraft knot the string ties to, a paper diamond
		Name = "Knot",
		AnchorPoint = rbx.Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 1, -s.knot / 2), -- device-check: ignore (inside a BillboardGui)
		Size = UDim2.fromOffset(s.knot, s.knot), -- device-check: ignore (Billboard px)
		Rotation = 45,
		BackgroundColor3 = Color3.fromHex(tokens.kraft),
	}, gui)
	outline(knot, "hairline")
	local tag = inst("Frame", {
		Name = "Tag",
		Size = UDim2.new(1, 0, 1, -s.knot),
		Rotation = CritterPlate.TILT,
		BackgroundColor3 = Color3.fromHex(tokens.paper),
	}, gui)
	inst("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, tag)
	outline(tag, "regular")
	local ribbon =
		inst("Frame", { Name = "Ribbon", Size = UDim2.new(0, 8, 1, 0), BorderSizePixel = 0 }, tag)
	inst("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, ribbon)
	local seal = h - s.knot - 16 -- the level seal fills the tag's height, inset
	local function text(name: string, role: string, props: { [string]: any }, parent: any): any
		props.Name, props.BackgroundTransparency = name, 1
		props.FontFace, props.TextSize =
			Theme.font(role, rbx.Font, rbx.Enum), Theme.size(role, env.phone)
		props.TextTruncate = rbx.Enum.TextTruncate.AtEnd
		return inst("TextLabel", props, parent)
	end
	local nameLabel = text("Title", "label", {
		Position = UDim2.fromOffset(16, 4), -- device-check: ignore (Billboard px)
		Size = UDim2.new(1, -(seal + 26), 0.55, -4),
		TextXAlignment = rbx.Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromHex(tokens.ink),
	}, tag)
	local word = text("Rarity", "body", {
		Position = UDim2.new(0, 16, 0.55, 0), -- device-check: ignore (inside a BillboardGui)
		Size = UDim2.new(1, -(seal + 26), 0.45, -4),
		TextXAlignment = rbx.Enum.TextXAlignment.Left,
	}, tag)
	local disc = inst("Frame", {
		Name = "Level",
		AnchorPoint = rbx.Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0), -- device-check: ignore (inside a BillboardGui)
		Size = UDim2.fromOffset(seal + 4, seal), -- device-check: ignore (Billboard px)
	}, tag)
	inst("UICorner", { CornerRadius = rbx.UDim.new(0.5, 0) }, disc)
	outline(disc, "regular")
	local level = text("Text", "label", { Size = UDim2.fromScale(1, 1) }, disc)

	local plate = { gui = gui }
	function plate.show(info: Info)
		local ribbonColour = Color3.fromHex(info.hex)
		ribbon.BackgroundColor3, disc.BackgroundColor3 = ribbonColour, ribbonColour
		nameLabel.Text, word.Text = info.name, info.word
		word.TextColor3 = Color3.fromHex(Theme.mix(info.hex, tokens.ink, 0.45))
		level.Text = string.format(env.levelText, info.level)
		local onSeal = Theme.textOn(Theme.derive(tokens, { accent = info.hex }), "accent")
		level.TextColor3 = Color3.fromHex(onSeal)
	end
	function plate.fade(alpha: number)
		for _, f in faders do
			f.node[f.prop] = f.base + (1 - f.base) * alpha
		end
		gui.Enabled = alpha < 1
	end
	return plate
end

return table.freeze(CritterPlate)
