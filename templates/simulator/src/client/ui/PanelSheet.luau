--!strict
-- PanelSheet (#1197): on an upright screen every menu card at Slots.panel moves to Slots.sheet,
-- a full-width bottom sheet in thumb reach. A paper pull tab drags it down to close, and the dim
-- scrim behind it closes it on a tap. Landscape keeps the centred card. shared/Sheet holds the
-- rules. The sheet slides up on Motion's sheet preset and snaps under reduced motion. Its one
-- scrim is made once, and a drag listens only while its own finger is down (the joystick thumb
-- is ignored). Client-only: it moves cards, never rewards.
--
--   require(script.ui.PanelSheet).mount(env, roots) -- after every root is registered

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Fit = require(ReplicatedStorage.Framework.device.Fit)
local Sheet = require(ReplicatedStorage.Simulator.Sheet)
local Slots = require(ReplicatedStorage.Simulator.Slots)
local Tokens = require(ReplicatedStorage.Simulator.Theme)
local Layers = require(script.Parent.Layers)

local PanelSheet = {}

local REST, PANEL = UDim2.fromScale(Slots.sheet.pos[1], Slots.sheet.pos[2]), Slots.panel
local function below(card: GuiObject, offset: number?): UDim2
	return REST + UDim2.fromOffset(0, offset or card.AbsoluteSize.Y) -- device-check: ignore (a drag offset below Slots.sheet)
end
local function make(class: string, props: { [string]: any }, parent: Instance): any
	local o = Instance.new(class)
	for k, v in props do
		(o :: any)[k] = v
	end
	o.Parent = parent
	return o
end

function PanelSheet.mount(env: any, roots: { [string]: GuiObject })
	local motion, layer = env.motion, env.layers.get("Panels")
	local adopted: { [GuiObject]: { grab: Frame, cap: UISizeConstraint, max: Vector2 } } = {}
	local upright, shown = false, nil :: GuiObject?
	local scrim = make("ImageButton", {
		Name = "SheetScrim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromHex(Tokens.base.ink),
		BackgroundTransparency = 1,
		ImageTransparency = 1,
		AutoButtonColor = false,
		Selectable = false,
		Visible = false,
	}, layer)
	local function dim()
		shown = nil
		for card in adopted do
			shown = if card.Visible and upright then card else shown
		end
		scrim.Visible = shown ~= nil
		if shown then
			scrim.ZIndex, scrim.BackgroundTransparency = shown.ZIndex - 1, 1
			motion.tween(scrim, "fade", { BackgroundTransparency = Sheet.DIM })
		end
	end
	local function shut(card: GuiObject)
		local tween = motion.tween(card, "sheetClose", { Position = below(card) })
		local function done()
			card.Visible, card.Position = false, REST
		end
		if tween then
			tween.Completed:Once(done)
		else
			done()
		end
	end
	scrim.Activated:Connect(function()
		if shown then
			shut(shown)
		end
	end)
	local function place(card: GuiObject)
		local a = adopted[card]
		Fit.apply(card, Sheet.slot(upright, Slots.sheet, PANEL))
		local cap = Sheet.cap(upright, Layers.PANEL.max)
		a.cap.MaxSize = if upright then Vector2.new(cap[1], cap[2]) else a.max
		a.grab.Visible = upright
	end
	-- Follows the finger that pressed the tab (a touch keeps one InputObject; a mouse moves).
	local function drag(card: GuiObject, input: InputObject)
		local y0, last, clock, offset, speed = input.Position.Y, input.Position.Y, os.clock(), 0, 0
		local mouse = input.UserInputType == Enum.UserInputType.MouseButton1 -- device-check: ignore (a pointer drag; Close and the scrim serve the pad)
		local moved = UserInputService.InputChanged:Connect(function(change: InputObject)
			if change == input or (mouse and change.UserInputType.Name == "MouseMovement") then
				local y, now = change.Position.Y, os.clock()
				offset = Sheet.follow(y - y0, card.AbsoluteSize.Y)
				speed, last, clock = Sheet.speed(y - last, now - clock), y, now
				card.Position = below(card, offset)
			end
		end)
		local ended
		ended = UserInputService.InputEnded:Connect(function(done: InputObject)
			if done == input or (mouse and done.UserInputType == input.UserInputType) then
				moved:Disconnect()
				ended:Disconnect()
				if Sheet.release(offset, speed, card.AbsoluteSize.Y) == "close" then
					shut(card)
				else
					motion.tween(card, "sheet", { Position = REST })
				end
			end
		end)
	end
	local function adopt(card: GuiObject)
		local atPanel = card.Size == UDim2.fromScale(PANEL.size[1], PANEL.size[2])
			and card.AnchorPoint == Vector2.new(PANEL.anchor[1], PANEL.anchor[2])
		if adopted[card] or not atPanel then
			return
		end
		local cap = card:FindFirstChildOfClass("UISizeConstraint")
		local max = if cap then cap.MaxSize else Vector2.new(math.huge, math.huge)
		local h = Sheet.HANDLE
		-- The hit strip: the header's middle half, clear of the title's start and of Close.
		local grab = make("Frame", {
			Name = "SheetGrab",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0), -- device-check: ignore (chrome inside a slot-placed card)
			Size = UDim2.new(0.5, 0, 0, 44), -- Sheet.HANDLE.hit: a 44 pt strip
			BackgroundTransparency = 1,
			Active = true, -- a drag on the tab never turns the camera
			ZIndex = card.ZIndex + 5,
		}, card)
		local tab = make("Frame", { -- the paper pull tab
			Name = "Tab",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, h.tabHeight), -- device-check: ignore (art inside the strip)
			Size = UDim2.fromOffset(h.tabWidth, h.tabHeight), -- device-check: ignore (art, not a target)
			BackgroundColor3 = Color3.fromHex(Tokens.base.kraft),
			BorderSizePixel = 0,
		}, grab)
		make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, tab)
		make(
			"UIStroke",
			{ Color = Color3.fromHex(Tokens.base.ink), Thickness = Tokens.stroke.hairline },
			tab
		)
		grab.InputBegan:Connect(function(input: InputObject)
			local kind = input.UserInputType.Name
			if upright and (kind == "Touch" or kind == "MouseButton1") then
				drag(card, input)
			end
		end)
		card:GetPropertyChangedSignal("Visible"):Connect(function()
			if upright and card.Visible then -- slide up from below the screen
				card.Position = below(card)
				motion.tween(card, "sheet", { Position = REST })
			end
			dim()
		end)
		adopted[card] = { grab = grab, cap = cap or make("UISizeConstraint", {}, card), max = max }
		place(card)
		dim() -- a card adopted already open (the Journey map on first open) gets its scrim
	end
	local function scan()
		for _, card in roots do
			adopt(card)
		end
	end
	local function orient()
		upright = Sheet.portrait(layer.AbsoluteSize.X, layer.AbsoluteSize.Y)
		for card in adopted do
			place(card)
		end
		dim()
	end
	layer:GetPropertyChangedSignal("AbsoluteSize"):Connect(orient)
	layer.ChildAdded:Connect(function()
		task.defer(scan) -- a card built on first open (the Journey map) joins roots after it parents
	end)
	orient()
	scan()
end

return table.freeze(PanelSheet)
