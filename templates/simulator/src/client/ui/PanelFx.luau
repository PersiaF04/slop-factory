--!strict
-- PanelFx (#1207): one transition language for every menu card. A card opens with a paper
-- unfold (a blank cream sheet over it parts from the crease out to its edges) and closes with a
-- fold (the blank sheet folds onto its crease and is gone). While any card is open the world
-- dims and softly blurs, and a scrim takes every tap on it, so no click, camera drag or
-- proximity prompt reaches the world; the HUD above it stays live, so menu buttons still switch
-- cards. shared/PanelFold holds the rules. Upright, the bottom sheet's slide is its transition
-- (#1197), so only the haze plays. Reduced motion snaps (no flaps); Effects: Lite keeps the dim
-- and drops the blur. Pooled: one scrim, one blur, one focus and two flaps, made once and
-- reused; the post effects are disabled whenever no card is open. Client-only: never rewards.
--
--   require(script.ui.PanelFx).mount(env, roots, close) -- close(card): true if it shut itself

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Prompts = game:GetService("ProximityPromptService")
local PanelFold = require(ReplicatedStorage.Simulator.PanelFold)
local Sheet = require(ReplicatedStorage.Simulator.Sheet)
local Tokens = require(ReplicatedStorage.Simulator.Theme)

local PanelFx = {}

local SCRIM_Z = 1000 -- over the Background layer's sky and paper, under every HUD layer

local function make(class: string, props: { [string]: any }, parent: Instance?): any
	local o = Instance.new(class)
	for k, v in props do
		(o :: any)[k] = v
	end
	o.Parent = parent
	return o
end

local function goal(r: PanelFold.Rect): { [string]: any }
	return { Position = UDim2.fromOffset(r.x, r.y), Size = UDim2.fromOffset(r.w, r.h) } -- device-check: ignore (art over a card's measured box)
end

function PanelFx.mount(env: any, roots: { [string]: GuiObject }, close: ((GuiObject) -> boolean)?)
	local motion, layer = env.motion, env.layers.get("Panels")
	local paper, kraft = Color3.fromHex(Tokens.base.paper), Color3.fromHex(Tokens.base.kraft)
	local crease = paper:Lerp(kraft, 1 - PanelFold.SHADE)
	local scrim = make("ImageButton", {
		Name = "PanelScrim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromHex(Tokens.base.ink),
		BackgroundTransparency = 1,
		ImageTransparency = 1,
		AutoButtonColor = false,
		Selectable = false, -- device-check: ignore (the scrim sinks taps; it never takes the selection)
		Active = true, -- sinks taps, clicks and camera drags before they reach the world
		ZIndex = SCRIM_Z,
		Visible = false,
	}, env.layers.get("Background"))
	make("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, scrim) -- full screen, never under 44 pt
	local blur = make("BlurEffect", { Name = "PanelBlur", Size = 0, Enabled = false })
	local focus = make("DepthOfFieldEffect", {
		Name = "PanelFocus",
		Enabled = false,
		FarIntensity = 0,
		NearIntensity = PanelFold.FOCUS.near,
		FocusDistance = PanelFold.FOCUS.distance,
		InFocusRadius = PanelFold.FOCUS.radius,
	})
	local flaps = {}
	for i, side in { "Top", "Bottom" } do
		local flap = make("Frame", {
			Name = "PanelFlap" .. side,
			BackgroundColor3 = paper,
			BorderSizePixel = 0,
			Visible = false,
		}, layer)
		make("UICorner", { CornerRadius = UDim.new(0, Tokens.radius.small) }, flap)
		make("UIStroke", { Color = crease, Thickness = Tokens.stroke.hairline }, flap)
		make("UIGradient", { -- shaded toward the crease, where the paper turns
			Rotation = if i == 1 then 90 else -90,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, paper),
				ColorSequenceKeypoint.new(0.6, paper),
				ColorSequenceKeypoint.new(1, crease),
			}),
		}, flap)
		flaps[i] = flap
	end

	local cards: { GuiObject } = {}
	local shown: GuiObject?, queued, hazeRun, flapRun = nil, false, 0, 0
	local function upright(): boolean
		return Sheet.portrait(layer.AbsoluteSize.X, layer.AbsoluteSize.Y)
	end
	-- Lay the two halves shut over `card`, then part ("unfold") or flatten ("fold") them.
	local function play(card: GuiObject, how: "unfold" | "fold")
		local pos, size, origin = card.AbsolutePosition, card.AbsoluteSize, layer.AbsolutePosition
		local box = { x = pos.X - origin.X, y = pos.Y - origin.Y, w = size.X, h = size.Y }
		local switching = how == "fold" and PanelFold.front(cards) ~= nil -- the next card unfolds
		if switching or upright() or not motion.enabled() or not PanelFold.drawn(box) then
			return
		end
		flapRun += 1
		local run, from, to = flapRun, PanelFold.shut(box), PanelFold.parted(box, how)
		local preset = if how == "unfold" then "panelUnfold" else "panelFold"
		for i, flap in flaps do
			local half = if i == 1 then "top" else "bottom"
			for k, v in goal(from[half]) do
				(flap :: any)[k] = v
			end
			flap.ZIndex, flap.Visible = card.ZIndex + 1, true
			local tween = motion.tween(flap, preset, goal(to[half]))
			if tween then
				tween.Completed:Once(function()
					if run == flapRun then -- a newer fold owns the flaps now
						flap.Visible = false
					end
				end)
			end
		end
	end
	-- Dim, blur and focus the world toward the open state, or clear and disable them.
	local function haze(open: boolean)
		hazeRun += 1
		local run, h, camera = hazeRun, PanelFold.haze(open, motion.lite()), workspace.CurrentCamera
		blur.Parent, focus.Parent = camera, camera
		blur.Enabled = blur.Enabled or h.blur > 0
		focus.Enabled = focus.Enabled or h.focus
		scrim.Visible = true
		motion.tween(blur, "fade", { Size = h.blur })
		motion.tween(focus, "fade", { FarIntensity = if h.focus then PanelFold.FOCUS.far else 0 })
		local fade = motion.tween(scrim, "fade", { BackgroundTransparency = h.dim })
		local function settle()
			if run == hazeRun and not open then
				blur.Enabled, focus.Enabled, scrim.Visible = false, false, false
			end
		end
		if fade then
			fade.Completed:Once(settle)
		else
			settle()
		end
		Prompts.Enabled = not open -- no prompt opens behind a card
	end
	-- After a batch of Visible changes (one card closing as another opens), haze once.
	local function refresh()
		queued = false
		local front = PanelFold.front(cards)
		if (front ~= nil) ~= (shown ~= nil) then
			haze(front ~= nil)
		end
		shown = front
	end
	scrim.Activated:Connect(function()
		if shown and not (close and close(shown)) then
			shown.Visible = false
		end
	end)
	local function adopt(card: GuiObject)
		if table.find(cards, card) then
			return
		end
		table.insert(cards, card)
		card:GetPropertyChangedSignal("Visible"):Connect(function()
			play(card, if card.Visible then "unfold" else "fold")
			if not queued then
				queued = true
				task.defer(refresh)
			end
		end)
	end
	local function scan()
		for _, card in roots do
			adopt(card)
		end
		refresh()
	end
	layer.ChildAdded:Connect(function()
		task.defer(scan) -- a card built on first open (the Journey map) joins roots after it parents
	end)
	scan()
end

return table.freeze(PanelFx)
