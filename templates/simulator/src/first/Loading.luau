--!strict
-- Paper-craft loading screen (#1165): ReplicatedFirst shows this while the place streams
-- so critters, eggs and kites don't pop in on a bare baseplate. The client script in this
-- folder wires the services and timers; everything here is pure or `rbx`-injected so the
-- Lune spec builds the same screen.

local LoadingExit = require("./LoadingExit")
local LoadingFly = require("./LoadingFly")
local LoadingKite = require("./LoadingKite")
local LoadingSky = require("./LoadingSky")

local Loading = {}
Loading.Sky = LoadingSky
Loading.Kite = LoadingKite
Loading.Exit = LoadingExit
Loading.Fly = LoadingFly

-- ReplicatedFirst runs before the theme modules finish replicating, so the paper palette
-- and face are copied here — the classic preset's look (Theme.luau stays the reference).
Loading.PAPER = {
	sky = "#5cc8ff", -- bright sky blues, no cream (Persia, 12-27)
	cloud = "#c4ecff",
	card = "#4cc3ff",
	shade = "#1a86d9",
	accent = "#ffd43b",
	ink = "#ffffff",
	outline = "#22303d",
}
Loading.FONT = "FredokaOne"

Loading.TIPS = {
	"Tip: hatch five of a kind, then fuse them into a Golden or Storm-Charged critter.",
	"Tip: Wind Shards from the Fuse Machine pay for the Enchant Altar.",
	"Tip: a fresh zone floats above spawn — the see-through gate shows its cost.",
	"Tip: streaks and quests pay out even when you skip the animation.",
}

-- The screen's own words in one table (#1427), so a translation swaps them in one place.
Loading.TEXT = {
	skip = "Skip",
	play = "Tap to play",
	status = "%d%%  ·  %s",
	done = "Ready",
	groups = {
		PetMeshes = "Critters",
		EggMeshes = "Eggs",
		KiteMeshes = "Kites",
		HudArt = "Interface",
	},
}

Loading.CAP_SECONDS = 12 -- a slow asset never blocks play
Loading.FADE_SECONDS = 0.4
Loading.TIP_SECONDS = 3.5
Loading.BAR_WIDTH = 240 -- px at scale 1; phones keep the card under ~90% of the width
Loading.CARD = { 340, 300 } -- the card's size at scale 1, in px
Loading.SHADE_DROP = 8 -- px the shade sheet sits below the card, at scale 1
-- The card grows with the screen's short side like the framework's Layout.scale (1 at 720),
-- up to MAX_SCALE. ReplicatedFirst runs before the framework replicates, so the numbers
-- are copied here.
Loading.REFERENCE_SHORT_SIDE = 720
Loading.MAX_SCALE = 1.5

-- Clamped progress fraction (a preload with nothing to load reads full).
function Loading.progress(done: number, total: number): number
	if total <= 0 then
		return 1
	end
	return math.clamp(done / total, 0, 1)
end

-- The bar never moves backwards (#1427): the shown fraction only rises, clamped to [0, 1].
function Loading.advance(shown: number, fraction: number): number
	return math.max(math.clamp(shown, 0, 1), math.clamp(fraction, 0, 1))
end

-- The line under the bar: the whole percent shown and the group loading now, or Ready.
function Loading.status(fraction: number, group: string?): string
	local pct = math.floor(math.clamp(fraction, 0, 1) * 100)
	if pct >= 100 then
		return Loading.TEXT.done
	elseif group == nil then
		return string.format("%d%%", pct)
	end
	return string.format(Loading.TEXT.status, pct, Loading.TEXT.groups[group] or group)
end

-- The card's UIScale for a viewport (#1427): a bigger card on tablets, desktops and
-- ultrawides. Never below 1, so phone text stays at 14 or more; the 340 px card already
-- fits a 390 px phone with margin to spare. Growing with the short side keeps the card and
-- its shade inside 90% of the width and 80% of the height from a landscape phone up.
function Loading.cardScale(viewport: { X: number, Y: number }): number
	local grow = math.min(viewport.X, viewport.Y) / Loading.REFERENCE_SHORT_SIDE
	return math.clamp(grow, 1, Loading.MAX_SCALE)
end

-- Sizes the built card and its shade for a viewport; the shade's drop grows with them.
function Loading.fit(rbx: any, screen: any, viewport: { X: number, Y: number })
	local scale = Loading.cardScale(viewport)
	for _, ui in screen.scales do
		ui.Scale = scale
	end
	screen.shade.Position = rbx.UDim2.fromScale(0.5, 0.5)
		+ rbx.UDim2.fromOffset(0, Loading.SHADE_DROP * scale)
end

-- Which tip shows `elapsed` seconds in: each holds TIP_SECONDS, then the next, wrapping.
function Loading.tipIndex(elapsed: number, count: number): number
	if count <= 0 then
		return 1
	end
	return math.floor(math.max(elapsed, 0) / Loading.TIP_SECONDS) % count + 1
end

-- The HUD's uploaded paper art as one preload target. ReplicatedFirst gets its id as a
-- script attribute because Config has not replicated yet; the hidden ImageLabel makes
-- PreloadAsync read it as image content rather than guessing from a bare string.
function Loading.uiArt(rbx: any, id: number?): { instance: any, group: string }?
	if not id or id <= 0 then
		return nil
	end
	local image = rbx.Instance.new("ImageLabel")
	image.Name, image.Visible, image.Image = "PreloadHudArt", false, `rbxassetid://{id}`
	return { instance = image, group = "HudArt" }
end

-- The content properties each preloadable class carries. PreloadAsync on a bare id string
-- guesses its type and logs "Asset type does not match" for every mesh (#1427), so the
-- loader preloads the Instance and the engine reads each property as its own type.
Loading.CONTENT = {
	MeshPart = { "MeshId", "TextureID" },
	SpecialMesh = { "MeshId", "TextureId" },
	Decal = { "Texture" },
	Texture = { "Texture" },
	ImageLabel = { "Image" },
	ImageButton = { "Image" },
	Sound = { "SoundId" },
}

-- Every instance under the asset folders that carries content, with its folder's name as
-- the group the screen names. An instance whose ids were all seen already is left out, so
-- progress counts real assets; first-seen order.
function Loading.targets(roots: { any }): { { instance: any, group: string } }
	local out, seen = {}, {}
	for _, root in roots do
		for _, d in root:GetDescendants() do
			local fresh = false
			for _, prop in Loading.CONTENT[d.ClassName] or {} do
				local ok, id = pcall(function()
					return d[prop]
				end)
				if ok and type(id) == "string" and #id > 0 and not seen[id] then
					seen[id], fresh = true, true
				end
			end
			if fresh then
				table.insert(out, { instance = d, group = root.Name })
			end
		end
	end
	return out
end

-- The screen: sky gradient, a torn-paper card (offset shade sheet, ink outline, inset light
-- stroke), title, tip line, the progress bar with a kite riding its fill, and a hidden
-- Skip. Returns the ScreenGui and the parts the script animates. `rbx` is the engine types.
-- `cloudImage` is the uploaded paperCloud id (the First script's attribute), if any.
function Loading.build(rbx: any, title: string, tip: string, cloudImage: number?): any
	local function colour(hex: string)
		local r = tonumber(hex:sub(2, 3), 16) or 0
		local g = tonumber(hex:sub(4, 5), 16) or 0
		local b = tonumber(hex:sub(6, 7), 16) or 0
		return rbx.Color3.fromRGB(r, g, b)
	end
	local function inst(class: string, props: { [string]: any }, parent: any): any
		local o = rbx.Instance.new(class)
		for k, v in props do
			o[k] = v
		end
		o.Parent = parent
		return o
	end
	local P = Loading.PAPER
	local Vector2 = rbx.Vector2 -- the device check reads literal `Vector2.new`
	local gui = inst("ScreenGui", {
		Name = "LoadingScreen",
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		DisplayOrder = 100,
		ClipToDeviceSafeArea = false, -- the sky runs under the notch and the rounded corners
		ScreenInsets = rbx.Enum.ScreenInsets.None,
		-- Sibling layering: the sky (clouds, hero kite) stays wholly under the card and its
		-- shade. Global let the near cloud band (ZIndex 3) cover the bar and the tip.
		ZIndexBehavior = rbx.Enum.ZIndexBehavior.Sibling,
	})
	local sky = inst("Frame", {
		Name = "Sky",
		Size = rbx.UDim2.fromScale(1, 1),
		BackgroundColor3 = colour(P.sky),
		BorderSizePixel = 0,
		ZIndex = 1,
	}, gui)
	local grad = rbx.Instance.new("UIGradient")
	grad.Rotation, grad.Color = 90, rbx.ColorSequence.new(colour(P.cloud), colour(P.sky))
	grad.Parent = sky
	local clouds =
		LoadingSky.build(rbx, sky, rbx.Color3.new(1, 1, 1), colour("#bfe6ff"), cloudImage)
	-- The offset sheet under the card is the paper-stack shadow.
	local shade = inst("Frame", {
		Name = "CardShade",
		AnchorPoint = rbx.Vector2.new(0.5, 0.5),
		Position = rbx.UDim2.fromScale(0.5, 0.5) + rbx.UDim2.fromOffset(0, Loading.SHADE_DROP),
		Size = rbx.UDim2.fromOffset(Loading.CARD[1], Loading.CARD[2]),
		BackgroundColor3 = colour(P.shade),
		BackgroundTransparency = 1, -- no stray sheet under the card
		BorderSizePixel = 0,
		ZIndex = 2,
	}, gui)
	local card = inst("Frame", {
		Name = "Card",
		AnchorPoint = rbx.Vector2.new(0.5, 0.5),
		Position = rbx.UDim2.fromScale(0.5, 0.5),
		Size = rbx.UDim2.fromOffset(Loading.CARD[1], Loading.CARD[2]),
		BackgroundColor3 = colour(P.card),
		BorderSizePixel = 0,
		ZIndex = 3,
	}, gui)
	-- One UIScale each on the card and its shade; Loading.fit sets them from the viewport.
	local scales = {
		inst("UIScale", { Name = "Fit" }, card),
		inst("UIScale", { Name = "Fit" }, shade),
	}
	inst("UICorner", { CornerRadius = rbx.UDim.new(0, 14) }, card)
	inst("UIStroke", { Color = colour(P.outline), Thickness = 2.5 }, card)
	inst("UIStroke", {
		Color = colour(P.ink),
		Thickness = 1,
		Transparency = 0.55,
		ApplyStrokeMode = rbx.Enum.ApplyStrokeMode.Border,
	}, card)
	local fibre = rbx.Instance.new("UIGradient")
	fibre.Rotation = 90
	fibre.Color = rbx.ColorSequence.new(rbx.Color3.new(1, 1, 1), colour("#dff2ff"))
	fibre.Parent = card
	local function label(name: string, pos: any, size: any, px: number, text: string): any
		return inst("TextLabel", {
			Name = name,
			Position = pos,
			Size = size,
			BackgroundTransparency = 1,
			Font = (rbx.Enum.Font :: any)[Loading.FONT],
			TextSize = px,
			TextColor3 = colour(P.ink),
			TextStrokeColor3 = colour(P.outline),
			TextStrokeTransparency = 0,
			Text = text,
		}, card)
	end
	local titleText =
		label("Title", rbx.UDim2.new(0, 16, 0, 64), rbx.UDim2.new(1, -32, 0, 44), 38, title)
	-- The logo kite sits behind the title; the hero kite flies in the sky behind the card.
	local kites = LoadingKite.build(rbx, sky, titleText, {
		accent = colour(P.accent),
		outline = colour(P.outline),
	})
	local tipText =
		label("Tip", rbx.UDim2.new(0, 16, 1, -56), rbx.UDim2.new(1, -32, 0, 40), 15, tip)
	tipText.TextWrapped = true
	label(
		"Status",
		rbx.UDim2.new(0, 16, 1, -152), -- rows: title, status, bar, Tap to play, tip
		rbx.UDim2.new(1, -32, 0, 16),
		14,
		Loading.status(0)
	)
	-- The progress bar; the kite rides the fill's leading edge.
	local bar = inst("Frame", {
		Name = "Bar",
		Position = rbx.UDim2.new(0.5, -Loading.BAR_WIDTH / 2, 1, -128),
		Size = rbx.UDim2.fromOffset(Loading.BAR_WIDTH, 14),
		BackgroundColor3 = colour(P.shade),
		BorderSizePixel = 0,
	}, card)
	inst("UICorner", { CornerRadius = rbx.UDim.new(0, 7) }, bar)
	inst("UIStroke", { Color = colour(P.outline), Thickness = 2 }, bar)
	local fill = inst("Frame", {
		Name = "Fill",
		Size = rbx.UDim2.fromScale(0, 1),
		BackgroundColor3 = colour(P.accent),
		BorderSizePixel = 0,
	}, bar)
	inst("UICorner", { CornerRadius = rbx.UDim.new(0, 7) }, fill)
	local kite = inst("Frame", {
		Name = "Kite",
		AnchorPoint = rbx.Vector2.new(0.5, 0.5),
		Position = rbx.UDim2.new(0, 0, 0.5, 0),
		Size = rbx.UDim2.fromOffset(18, 18),
		Rotation = 45,
		BackgroundColor3 = colour(P.accent),
		BorderSizePixel = 0,
	}, bar)
	inst("UIStroke", { Color = colour(P.outline), Thickness = 2 }, kite)
	local tail = inst("Frame", {
		Name = "Tail",
		AnchorPoint = rbx.Vector2.new(0.5, 0),
		Position = rbx.UDim2.new(0.5, 0, 1, 0),
		Size = rbx.UDim2.fromOffset(3, 14),
		Rotation = -30,
		BackgroundColor3 = colour(P.outline),
		BorderSizePixel = 0,
	}, kite)
	tail.BackgroundTransparency = 0.4
	local skip = inst("TextButton", {
		Name = "Skip",
		AnchorPoint = rbx.Vector2.new(1, 0), -- the card's top corner, clear of the tip
		Position = rbx.UDim2.new(1, -10, 0, 10),
		Size = rbx.UDim2.fromOffset(64, 44),
		Visible = false,
		BackgroundColor3 = colour("#ff4d5e"),
		Font = (rbx.Enum.Font :: any)[Loading.FONT],
		TextSize = 16,
		TextColor3 = colour(P.ink),
		TextStrokeColor3 = colour(P.outline),
		TextStrokeTransparency = 0.6,
		Text = Loading.TEXT.skip,
	}, card)
	inst("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, skip)
	inst("UICorner", { CornerRadius = rbx.UDim.new(0, 8) }, skip)
	inst("UIStroke", { Color = colour(P.outline), Thickness = 2 }, skip)
	local play, teeth = LoadingExit.build(rbx, card, sky, Loading.TEXT.play, {
		accent = colour(P.accent),
		outline = colour(P.outline),
		shade = colour(P.shade),
		font = Loading.FONT,
	})
	return {
		gui = gui,
		play = play,
		teeth = teeth,
		card = card,
		shade = shade,
		scales = scales,
		fill = fill,
		kite = kite,
		tip = tipText,
		status = card:FindFirstChild("Status"),
		skip = skip,
		clouds = clouds,
		kites = kites,
	}
end

return Loading
