--!strict
-- Client banner for onboarding: shows the server's highlighted step, then the next goal.
-- Scale-sized, inside the safe area, text never below 14 (device rules from #115).
local Onboarding = require("./Onboarding")

local OnboardingHint = {}

-- What the banner says for a pair of attribute values; nil hides it.
function OnboardingHint.text(hint: string?, goal: string?): string?
	if hint then
		return hint
	elseif goal then
		return `Next goal: {goal}`
	end
	return nil
end

-- Is the banner paused? U4 (#1761): the caller's session attribute (a minigame's id)
-- is set while a session holds the player.
function OnboardingHint.paused(player: any, attr: string?): boolean
	local id = attr and player:GetAttribute(attr)
	return type(id) == "string" and id ~= ""
end

-- `y` is the banner's top edge as a fraction of the screen (default 0.16, under the HUD).
-- `pauseAttr` hides the banner while the attribute is set (a running minigame, #1761).
function OnboardingHint.mount(
	gui: GuiBase2d,
	player: Player,
	y: number?,
	pauseAttr: string?
): TextLabel
	if gui:IsA("ScreenGui") then
		gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	end
	local label = Instance.new("TextLabel")
	label.Name = "OnboardingHint"
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position, label.Size = UDim2.fromScale(0.5, y or 0.16), UDim2.fromScale(0.5, 0.07)
	label.BackgroundTransparency, label.TextScaled = 0.3, true
	local size = Instance.new("UITextSizeConstraint")
	size.MinTextSize, size.Parent = 14, label
	local paused = OnboardingHint.paused(player, pauseAttr)
	local function refresh()
		if paused then
			label.Visible = false
			return
		end
		local text = OnboardingHint.text(
			player:GetAttribute(Onboarding.HINT) :: string?,
			player:GetAttribute(Onboarding.GOAL) :: string?
		)
		label.Text, label.Visible = text or "", text ~= nil
	end
	player:GetAttributeChangedSignal(Onboarding.HINT):Connect(refresh)
	player:GetAttributeChangedSignal(Onboarding.GOAL):Connect(refresh)
	if pauseAttr then
		player:GetAttributeChangedSignal(pauseAttr):Connect(function()
			paused = OnboardingHint.paused(player, pauseAttr)
			refresh()
		end)
	end
	refresh()
	label.Parent = gui
	return label
end

return OnboardingHint
