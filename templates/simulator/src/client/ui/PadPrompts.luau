--!strict
-- PadPrompts (#1195): the gamepad's button prompts, a paper tag pinned across the open card's
-- bottom edge that reads "(A) Select  (B) Back". It shows only while
-- UserInputService.PreferredInput is Gamepad. Each glyph is the platform's own button art
-- (GetImageForKeyCode, so a PlayStation pad sees its own shapes) on a kraft disc. The words come
-- from shared/PadNav.TEXT. One tag is built once and moves between cards. It pops in on Motion's
-- pulse, which snaps under reduced motion. client/ui/PadNav calls `at(card)` as cards open and
-- close, and as the preferred input changes.
--
--   local prompts = require(script.Parent.PadPrompts).new(env) -- prompts.at(card or nil)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Device = require(ReplicatedStorage.Framework.device.Device)
local Rules = require(ReplicatedStorage.Simulator.PadNav)
local Tokens = require(ReplicatedStorage.Simulator.Theme)

local PadPrompts = {}

local DISC = 32 -- px: a glyph disc, sized to the label's line

local function make(class: string, props: { [string]: any }, parent: Instance?): any
	local o = Instance.new(class)
	for k, v in props do
		(o :: any)[k] = v
	end
	o.Parent = parent
	return o
end
local function row(parent: Instance, gap: number)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, gap),
	}, parent)
end

function PadPrompts.new(env: any)
	local motion = env.motion
	local ink = Color3.fromHex(Tokens.base.ink)
	local phone = Device.read().smallScreen
	local tag = make("Frame", {
		Name = "PadPrompts",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -16, 1, 0), -- device-check: ignore (pinned across a card's bottom edge)
		Size = UDim2.new(0, 0, 0, DISC + 8), -- device-check: ignore (AutomaticSize X; art, not a target)
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Color3.fromHex(Tokens.base.paper),
		Rotation = -2, -- a hand-pinned paper tag
		Visible = false,
	})
	make("UICorner", { CornerRadius = UDim.new(0, Tokens.radius.small) }, tag)
	make("UIStroke", { Color = ink, Thickness = Tokens.stroke.regular }, tag)
	make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 12) }, tag)
	row(tag, 14)
	local glyphs: { [ImageLabel]: Enum.KeyCode } = {}
	for i, p in Rules.PROMPTS do
		local item = make("Frame", {
			LayoutOrder = i,
			Size = UDim2.fromScale(0, 1),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
		}, tag)
		row(item, 6)
		local disc = make("Frame", {
			Size = UDim2.new(0, DISC, 0, DISC), -- device-check: ignore (glyph art, not a target)
			BackgroundColor3 = Color3.fromHex(Tokens.base.kraft),
		}, item)
		make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, disc)
		make("UIStroke", { Color = ink, Thickness = Tokens.stroke.hairline }, disc)
		local glyph = make("ImageLabel", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5), -- device-check: ignore (centred in its glyph disc)
			Size = UDim2.fromScale(0.78, 0.78),
			BackgroundTransparency = 1,
			ScaleType = Enum.ScaleType.Fit,
		}, disc)
		glyphs[glyph] = (Enum.KeyCode :: any)[p.key]
		local label = make("TextLabel", {
			LayoutOrder = 2,
			Size = UDim2.fromScale(0, 1),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
			Text = Rules.TEXT[p.text],
			FontFace = Tokens.font("label", Font, Enum),
			TextSize = Tokens.size("label", phone),
			TextColor3 = ink,
		}, item)
		make("UITextSizeConstraint", { MinTextSize = 14 }, label)
	end
	local self = {}
	-- Pins the tag to `card` while the gamepad leads, else hides it (nil: no card open).
	function self.at(card: GuiObject?)
		local show = card ~= nil and Rules.pad(UserInputService.PreferredInput.Name)
		if not show or not card then
			tag.Visible = false
			return
		end
		for glyph, key in glyphs do -- the pad in hand may have changed since the last card
			glyph.Image = UserInputService:GetImageForKeyCode(key)
		end
		tag.ZIndex = card.ZIndex + 6
		local fresh = tag.Parent ~= card or not tag.Visible
		tag.Parent, tag.Visible = card, true
		if fresh then
			motion.scale(tag, "pulse")
		end
	end
	return self
end

return table.freeze(PadPrompts)
