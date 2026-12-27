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
	sky = "#8ec9ea",
	cloud = "#cfeaf8",
	card = "#f6ecd6",
	shade = "#c9b285",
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
	groups = { PetMeshes = "Critters", EggMeshes = "Eggs", KiteMeshes = "Kites" },
}

Loading.CAP_SECONDS = 12 -- a slow asset never blocks play
Loading.FADE_SECONDS = 0.4
Loading.TIP_SECONDS = 3.5
Loading.BAR_WIDTH = 240 -- px at scale 1; phones keep the card under ~90% of the width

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

-- Which tip shows `elapsed` seconds in: each holds TIP_SECONDS, then the next, wrapping.
function Loading.tipIndex(elapsed: number, count: number): number
	if count <= 0 then
		return 1
	end
	return math.floor(math.max(elapsed, 0) / Loading.TIP_SECONDS) % count + 1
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
function Loading.build(rbx: any, title: string, tip: string): any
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
	})
	local sky = inst("Frame", {
		Name = "Sky",
		Size = rbx.UDim2.fromScale(1, 1),
		BackgroundColor3 = colour(P.sky),
		BorderSizePixel = 0,
	}, gui)
	local grad = rbx.Instance.new("UIGradient")
	grad.Rotation, grad.Color = 90, rbx.ColorSequence.new(colour(P.cloud), colour(P.sky))
	grad.Parent = sky
	local clouds = LoadingSky.build(rbx, sky, colour(P.card), colour(P.shade))
	-- The offset sheet under the card is the paper-stack shadow.
	inst("Frame", {
		Name = "CardShade",
		AnchorPoint = rbx.Vector2.new(0.5, 0.5),
		Position = rbx.UDim2.fromScale(0.5, 0.5) + rbx.UDim2.fromOffset(0, 8),
		Size = rbx.UDim2.fromOffset(340, 300),
		BackgroundColor3 = colour(P.shade),
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
	}, gui)
	local card = inst("Frame", {
		Name = "Card",
		AnchorPoint = rbx.Vector2.new(0.5, 0.5),
		Position = rbx.UDim2.fromScale(0.5, 0.5),
		Size = rbx.UDim2.fromOffset(340, 300),
		BackgroundColor3 = colour(P.card),
		BorderSizePixel = 0,
	}, gui)
	inst("UICorner", { CornerRadius = rbx.UDim.new(0, 14) }, card)
	inst("UIStroke", { Color = colour(P.outline), Thickness = 2.5 }, card)
	inst("UIStroke", {
		Color = colour(P.ink),
		Thickness = 1,
		Transparency = 0.55,
		ApplyStrokeMode = rbx.Enum.ApplyStrokeMode.Border,
	}, card)
	local fibre = rbx.Instance.new("UIGradient")
	fibre.Rotation = 25
	fibre.Color = rbx.ColorSequence.new(colour(P.card), colour(P.shade))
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
			TextStrokeTransparency = 0.6,
			Text = text,
		}, card)
	end
	local titleText =
		label("Title", rbx.UDim2.new(0, 16, 0, 18), rbx.UDim2.new(1, -32, 0, 44), 34, title)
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
		rbx.UDim2.new(0, 16, 1, -96),
		rbx.UDim2.new(1, -32, 0, 16),
		14,
		Loading.status(0)
	)
	-- The progress bar; the kite rides the fill's leading edge.
	local bar = inst("Frame", {
		Name = "Bar",
		Position = rbx.UDim2.new(0.5, -Loading.BAR_WIDTH / 2, 1, -78),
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
		AnchorPoint = rbx.Vector2.new(1, 1),
		Position = rbx.UDim2.new(1, -16, 1, -10),
		Size = rbx.UDim2.fromOffset(72, 44),
		Visible = false,
		BackgroundColor3 = colour(P.shade),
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
