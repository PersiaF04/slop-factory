--!strict
-- Client settings menu for Accessibility: a gear button opens three rows (text size, reduced
-- motion, camera shake). Taps send the SetAccessibility intent; the server's AccessibilitySync
-- reply is the truth the rows show. Scale-sized, inside the safe area, 44+ touch targets, text
-- never below 14 (device rules from #115). Labels come from this string table.
local Accessibility = require("./Accessibility")

local AccessibilityMenu = {}

AccessibilityMenu.STRINGS = {
	open = "A11y",
	title = "Accessibility",
	textScale = "Text size",
	reducedMotion = "Reduced motion",
	cameraShake = "Camera shake",
	on = "On",
	off = "Off",
}

-- Rows to show for the settings: label, value text and the value a tap would send.
function AccessibilityMenu.rows(
	settings: Accessibility.Settings
): { { key: string, text: string, next: any } }
	local strings = AccessibilityMenu.STRINGS
	local scales = Accessibility.TEXT_SCALES
	local index = table.find(scales, settings.textScale) or 1
	local rows = {
		{
			key = "textScale",
			text = `{strings.textScale}: {math.floor(settings.textScale * 100 + 0.5)}%`,
			next = scales[index % #scales + 1],
		},
	}
	for _, key in { "reducedMotion", "cameraShake" } do
		local value: boolean = (settings :: any)[key]
		table.insert(rows, {
			key = key,
			text = `{(strings :: any)[key]}: {if value then strings.on else strings.off}`,
			next = not value,
		})
	end
	return rows
end

-- `remotes` holds SetAccessibility, RequestAccessibility and AccessibilitySync (the server's
-- Accessibility.serve). Returns the panel; `onChange(settings)` runs on every sync.
function AccessibilityMenu.mount(
	gui: ScreenGui,
	remotes: Instance,
	onChange: ((Accessibility.Settings) -> ())?
): Frame
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local remote: any = remotes
	local function make(className: string, props: { [string]: any }, parent: Instance): any
		local instance = Instance.new(className)
		for key, value in props do
			(instance :: any)[key] = value
		end
		instance.Parent = parent
		return instance
	end
	local gear = make("TextButton", {
		Name = "AccessibilityButton",
		Text = AccessibilityMenu.STRINGS.open,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(0.99, 0.01),
		Size = UDim2.fromOffset(44, 44),
		TextScaled = true,
	}, gui)
	make("UITextSizeConstraint", { MinTextSize = 14 }, gear)
	local panel = make("Frame", {
		Name = "AccessibilityPanel",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(0.99, 0.08),
		Size = UDim2.fromScale(0.4, 0.3),
		Visible = false,
	}, gui)
	make("UIListLayout", {}, panel)
	make("TextLabel", {
		Text = AccessibilityMenu.STRINGS.title,
		Size = UDim2.fromScale(1, 0.25),
		TextScaled = true,
	}, panel)
	local buttons, current = {}, {}
	local function show(settings: Accessibility.Settings)
		current = AccessibilityMenu.rows(settings)
		for index, row in current do
			local button = buttons[index]
			if not button then
				button = make(
					"TextButton",
					{ Size = UDim2.new(1, 0, 0.25, 0), TextScaled = true },
					panel
				)
				make("UITextSizeConstraint", {}, button)
				buttons[index] = button
				button.Activated:Connect(function()
					local tapped = current[index]
					remote.SetAccessibility:FireServer(tapped.key, tapped.next)
				end)
			end
			button.Text = row.text
			button.UITextSizeConstraint.MinTextSize = Accessibility.textSize(settings, 14)
		end
		if onChange then
			onChange(settings)
		end
	end
	gear.Activated:Connect(function()
		panel.Visible = not panel.Visible
	end)
	remote:WaitForChild("AccessibilitySync").OnClientEvent:Connect(show)
	remote.RequestAccessibility:FireServer()
	return panel
end

return AccessibilityMenu
