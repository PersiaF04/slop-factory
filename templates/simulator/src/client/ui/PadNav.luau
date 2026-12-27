--!strict
-- PadNav (#1195): gamepad and console navigation for every menu card. The selection is a paper
-- ring: an ink outline around a gold band, popping in on Motion's pulse each time it moves. It is
-- drawn still under reduced motion. Each card is a SelectionGroup that the selection cannot
-- leave. A card opened under the gamepad selects its first button in reading order (Close last).
-- B (Backspace on a keyboard) closes it, and the selection goes back to the HUD button that opened
-- it. While the gamepad leads, PadPrompts pins an A Select / B Back tag to the card. B is bound
-- only while a card is open, so it never sinks the button elsewhere. shared/PadNav holds the
-- rules. An open or a B close sends one PadNav intent for server/PadTaps' analytics.
-- Client-only: it moves the selection, never rewards.
--
--   require(script.ui.PadNav).mount(env, roots, remotes) -- after every root is registered

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Actions = require(ReplicatedStorage.Framework.device.Actions)
local Rules = require(ReplicatedStorage.Simulator.PadNav)
local Tokens = require(ReplicatedStorage.Simulator.Theme)

local PadNav = {}

local BACK = "PadNavBack"

local function make(class: string, props: { [string]: any }, parent: Instance?): any
	local o = Instance.new(class)
	for k, v in props do
		(o :: any)[k] = v
	end
	o.Parent = parent
	return o
end

-- The paper ring, as PlayerGui.SelectionImageObject: sized off the selected button, RING.outset px
-- outside it. Returns the ring and its ink stroke (the one that pops).
local function ring(): (Frame, UIStroke)
	local out = Rules.RING.outset
	local frame = make("Frame", {
		Name = "PadRing",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(-out, -out), -- device-check: ignore (relative to the selected button)
		Size = UDim2.new(1, out * 2, 1, out * 2), -- device-check: ignore (wraps the selected button)
	})
	make("UICorner", { CornerRadius = UDim.new(0, Tokens.radius.small + out) }, frame)
	local ink = make("UIStroke", {
		Color = Color3.fromHex(Tokens.base.ink),
		Thickness = Rules.RING.thick,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, frame)
	local band = make("Frame", { -- the gold band just inside the ink, so it reads on any card
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(1, 1), -- device-check: ignore (art inside the ring)
		Size = UDim2.new(1, -2, 1, -2), -- device-check: ignore (art inside the ring)
	}, frame)
	make("UICorner", { CornerRadius = UDim.new(0, Tokens.radius.small + out - 1) }, band)
	make("UIStroke", {
		Color = Color3.fromHex(Tokens.base.premium),
		Thickness = Tokens.stroke.regular,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, band)
	return frame, ink
end

-- Shown on screen: it and every ancestor up to its ScreenGui are Visible.
local function onScreen(o: Instance?): boolean
	while o and o:IsA("GuiObject") do
		if not o.Visible then
			return false
		end
		o = o.Parent
	end
	return o ~= nil and o:IsA("LayerCollector") and o.Enabled
end

function PadNav.mount(env: any, roots: { [string]: GuiObject }, remotes: Instance)
	local motion = env.motion
	local function send(kind: string) -- analytics only; never waits on the remote
		local intent = remotes:FindFirstChild("PadNav")
		if intent and intent:IsA("RemoteEvent") then
			intent:FireServer(kind)
		end
	end
	local frame, ink = ring()
	local prompts = require(script.Parent.PadPrompts).new(env)
	local gui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	gui.SelectionImageObject = frame
	local function pad(): boolean
		return Rules.pad(UserInputService.PreferredInput.Name)
	end
	GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
		if GuiService.SelectedObject then
			local from, to = Rules.ring(not motion.enabled())
			ink.Thickness = from
			motion.tween(ink, "pulse", { Thickness = to })
		end
	end)
	local adopted: { [GuiObject]: boolean } = {}
	local before: GuiObject? = nil -- the HUD button selected when the open card opened
	local function shown(): { [string]: boolean }
		local map = {}
		for name, card in roots do
			map[name] = card.Visible
		end
		return map
	end
	local function back(state: Enum.UserInputState)
		local name = Rules.open(shown())
		if state == Enum.UserInputState.Begin and name then
			roots[name].Visible = false
			send("back")
		end
	end
	local function enter(card: GuiObject)
		local buttons, boxes = {}, {}
		for _, o in card:GetDescendants() do
			if o:IsA("GuiButton") and o.Selectable and onScreen(o) then
				table.insert(buttons, o)
				local at = o.AbsolutePosition
				table.insert(boxes, { x = at.X, y = at.Y, close = o.Name == "Close" })
			end
		end
		local i = Rules.entry(boxes)
		if i then
			GuiService.SelectedObject = buttons[i]
		end
	end
	local function tag() -- the A/B prompt tag rides the open card (client/ui/PadPrompts)
		local name = Rules.open(shown())
		prompts.at(if name then roots[name] else nil)
	end
	local function changed(card: GuiObject)
		local open = Rules.open(shown())
		if card.Visible then
			local sel = GuiService.SelectedObject
			before = if sel and not sel:IsDescendantOf(card) then sel else before
			Actions.bind(ContextActionService, BACK, {
				title = Rules.TEXT.back,
				keyboard = { (Enum.KeyCode :: any)[Rules.BACK.key] },
				gamepad = { (Enum.KeyCode :: any)[Rules.BACK.pad] },
				menu = true, -- each card's Close is the touch target
			}, back)
			if pad() then
				task.defer(enter, card) -- after its rows lay out (and a lazy card builds them)
				send("open")
			end
		elseif open == nil then
			Actions.unbind(ContextActionService, BACK)
			local sel = GuiService.SelectedObject
			if sel == nil or sel:IsDescendantOf(card) then
				local target = Rules.restore(before, before ~= nil and onScreen(before))
				GuiService.SelectedObject = if pad() then target else nil
			end
			before = nil
		end
		tag()
	end
	local function adopt(card: GuiObject)
		if adopted[card] then
			return
		end
		adopted[card] = true
		card.SelectionGroup = true -- the selection stays on the open card
		local stop = Enum.SelectionBehavior.Stop
		card.SelectionBehaviorUp, card.SelectionBehaviorDown = stop, stop
		card.SelectionBehaviorLeft, card.SelectionBehaviorRight = stop, stop
		card:GetPropertyChangedSignal("Visible"):Connect(function()
			changed(card)
		end)
	end
	local function scan()
		for _, card in roots do
			adopt(card)
		end
	end
	env.layers.get("Panels").ChildAdded:Connect(function()
		task.defer(scan) -- a card built on first open (the Journey map) joins roots after it parents
	end)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		local name = Rules.open(shown())
		if name and pad() and GuiService.SelectedObject == nil then
			enter(roots[name]) -- picked up a pad with a card already open
		end
		tag()
	end)
	scan()
end

return table.freeze(PadNav)
