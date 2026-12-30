--!strict
-- Client settings panel for Accessibility (#339): a gear opens three rows (text size,
-- reduced motion, camera shake). Taps send the SetAccessibility intent; the server's
-- AccessibilitySync reply is the truth the rows show. `style` carries the host ScreenGui,
-- an optional ContextActionService slice and the base text size. Every Roblox global goes
-- through AccessibilityPanel.ui so a Lune spec can mount the panel on fake Instances.
-- Device rules: gear and rows carry MinSize = Vector2.new(44, 44) via ui.vec; the open
-- action binds Enum.KeyCode.ButtonY through device/Actions.

local Accessibility = require("./Accessibility")
local Actions = require("./device/Actions")

local AccessibilityPanel = {}

AccessibilityPanel.STRINGS = {
	open = "Settings",
	title = "Accessibility",
	textScale = "Text size",
	reducedMotion = "Reduced motion",
	cameraShake = "Camera shake",
	soundEffects = "Sound effects",
	goalHints = "Goal hints",
	invertY = "Invert up/down",
	rarityCues = "Colour-blind cues",
	on = "On",
	off = "Off",
}
export type Strings = typeof(AccessibilityPanel.STRINGS)

-- `menu`: the host's menu opens the panel through `toggle`, so it draws no gear (#722).
-- `cues`: the host draws rarity patterns and icons, so the panel shows their row (#1196).
-- `skip`: keys the host draws as its own controls (the card's grouped toggles, #1756).
export type Host = {
	gui: any,
	cas: Actions.Service?,
	minText: number?,
	menu: boolean?,
	cues: boolean?,
	skip: { [string]: boolean }?,
}

-- Every Roblox global the panel needs, swappable in specs.
AccessibilityPanel.ui = {
	scale = function(x: number, y: number)
		return (UDim2 :: any).fromScale(x, y)
	end,
	udim = function(x: number, y: number)
		return (UDim :: any).new(x, y)
	end,
	vec = function(x: number, y: number)
		return (Vector2 :: any).new(x, y)
	end,
	began = function()
		return (Enum :: any).UserInputState.Begin
	end,
	safeInsets = function()
		return (Enum :: any).ScreenInsets.CoreUISafeInsets
	end,
	autosizeY = function()
		return (Enum :: any).AutomaticSize.Y
	end,
	key = function(name: string)
		return (Enum :: any).KeyCode[name]
	end,
	make = function(className: string, props: { [string]: any }, parent: any): any
		local node = (Instance :: any).new(className)
		for key, value in props do
			node[key] = value
		end
		node.Parent = parent
		return node
	end,
}

-- Rows for the settings: label text and the value a tap would send. `cues` adds the
-- colour-blind rarity cues row for a host that draws them; `skip` drops keys the host
-- renders with its own controls.
function AccessibilityPanel.rows(
	settings: Accessibility.Settings,
	strings: Strings,
	cues: boolean?,
	skip: { [string]: boolean }?
): { { key: string, text: string, next: any } }
	local scales = Accessibility.TEXT_SCALES
	local index = table.find(scales, settings.textScale) or 1
	local rows: { { key: string, text: string, next: any } } = {
		{
			key = "textScale",
			text = `{strings.textScale}: {math.floor(settings.textScale * 100 + 0.5)}%`,
			next = scales[index % #scales + 1],
		},
	}
	local keys = { "reducedMotion", "cameraShake", "soundEffects", "goalHints", "invertY" }
	if cues then
		table.insert(keys, "rarityCues")
	end
	for _, key in keys do
		if skip and skip[key] then
			continue
		end
		local value: boolean = (settings :: any)[key] == true
		table.insert(rows, {
			key = key,
			text = `{(strings :: any)[key]}: {if value then strings.on else strings.off}`,
			next = not value,
		})
	end
	return rows
end

-- Mounts under style.gui; returns the root frame, gear, row buttons, sync(settings) and
-- applyText(node), which stamps a UITextSizeConstraint at the player's scale on any HUD label and keeps it
-- updated on every sync.
function AccessibilityPanel.mount(remotes: any, strings: Strings?, style: Host)
	local ui = strings or AccessibilityPanel.STRINGS
	local host = style :: Host
	local make, gui = AccessibilityPanel.ui.make, host.gui
	local base = host.minText or 14
	gui.ScreenInsets = AccessibilityPanel.ui.safeInsets()

	local gear = if host.menu
		then nil
		else make("TextButton", {
			Name = "AccessibilityButton",
			Text = ui.open,
			AnchorPoint = AccessibilityPanel.ui.vec(1, 0),
			Position = AccessibilityPanel.ui.scale(0.99, 0.01),
			Size = AccessibilityPanel.ui.scale(0.07, 0.05),
			TextScaled = true,
		}, gui)
	if gear then
		make("UITextSizeConstraint", { MinTextSize = base }, gear)
		make("UISizeConstraint", { MinSize = AccessibilityPanel.ui.vec(44, 44) }, gear)
	end

	local panel = make("Frame", {
		Name = "AccessibilityPanel",
		AnchorPoint = AccessibilityPanel.ui.vec(1, 0),
		Position = AccessibilityPanel.ui.scale(0.99, 0.08),
		Size = AccessibilityPanel.ui.scale(0.4, 0),
		AutomaticSize = AccessibilityPanel.ui.autosizeY(),
		Visible = false,
	}, gui)
	make("UIListLayout", { Padding = AccessibilityPanel.ui.udim(0, 4) }, panel)
	make("TextLabel", {
		Name = "Title",
		Text = ui.title,
		Size = AccessibilityPanel.ui.scale(1, 0),
		AutomaticSize = AccessibilityPanel.ui.autosizeY(),
		TextWrapped = true,
		TextScaled = true,
		BackgroundTransparency = 1,
	}, panel)

	local buttons, scaled: { any }, settings = {}, {}, Accessibility.defaults()
	local current = AccessibilityPanel.rows(settings, ui, host.cues, host.skip)
	local function show(next: Accessibility.Settings)
		settings = next
		current = AccessibilityPanel.rows(next, ui, host.cues, host.skip)
		for index, row in current do
			local button = buttons[index]
			if not button then
				button = make("TextButton", {
					Name = `Row{index}`,
					Size = AccessibilityPanel.ui.scale(1, 0),
					AutomaticSize = AccessibilityPanel.ui.autosizeY(),
					TextWrapped = true,
					TextScaled = true,
				}, panel)
				make("UITextSizeConstraint", {}, button)
				make("UISizeConstraint", { MinSize = AccessibilityPanel.ui.vec(44, 44) }, button)
				buttons[index] = button
				button.Activated:Connect(function()
					local tapped = current[index]
					remotes.SetAccessibility:FireServer(tapped.key, tapped.next)
				end)
			end
			button.Text = row.text
			button.UITextSizeConstraint.MinTextSize = Accessibility.textSize(next, base)
		end
		for _, node in scaled do
			node.UITextSizeConstraint.MinTextSize = Accessibility.textSize(next, base)
		end
	end

	local function toggle()
		panel.Visible = not panel.Visible
	end
	if gear then
		gear.Activated:Connect(toggle)
	end
	if host.cas then
		local began = AccessibilityPanel.ui.began()
		Actions.bind(host.cas, "AccessibilityMenu", {
			title = ui.open,
			keyboard = { AccessibilityPanel.ui.key("F4") },
			gamepad = { AccessibilityPanel.ui.key("ButtonY") },
			menu = host.menu,
		}, function(state) -- on the press only: the release would close it again
			if state == began then
				toggle()
			end
		end)
	end
	remotes.AccessibilitySync.OnClientEvent:Connect(show)
	show(settings)

	return {
		root = panel,
		gear = gear,
		buttons = buttons,
		toggle = toggle,
		-- Shows synced settings: a host with its own sync listener passes them on, since a
		-- join push queued before the client connects reaches only the first listener.
		sync = show,
		-- Applies Accessibility.textSize to a HUD label; the constraint follows every sync.
		applyText = function(node: any)
			local constraint = node:FindFirstChildOfClass("UITextSizeConstraint")
				or make("UITextSizeConstraint", {}, node)
			constraint.MinTextSize = Accessibility.textSize(settings, base)
			table.insert(scaled, node)
		end,
	}
end

return AccessibilityPanel
