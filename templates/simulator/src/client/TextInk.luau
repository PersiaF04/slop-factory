--!strict
-- TextInk on screen (shared/TextInk): every label in the game's ScreenGuis passes the one
-- dark-text rule when it appears and whenever its colour changes, so no module can bring the
-- thick black text back. Text boxes (what a player types), Roblox's own chat and the spin
-- wheel ("Roulette", rebuilt in #2185 with its own look) are left alone.
local TextInk = require(game:GetService("ReplicatedStorage"):WaitForChild("Simulator").TextInk)

local Ink = {}

local SKIP = table.freeze({ Chat = true, BubbleChat = true })
-- Class sets by name: this module reads labels and buttons, it never makes one.
local TEXT = table.freeze({ TextLabel = true, TextButton = true })
local IMAGE = table.freeze({ ImageLabel = true, ImageButton = true })

-- The colour behind `gui`: the nearest shown fill, or nil when an image or nothing is behind it.
local function fillOf(gui: Instance): string?
	local node: Instance? = gui
	while node and node:IsA("GuiObject") do
		if IMAGE[node.ClassName] and (node :: any).Image ~= "" then
			return nil
		elseif node.BackgroundTransparency < 0.5 then
			return "#" .. node.BackgroundColor3:ToHex()
		end
		node = node.Parent
	end
	return nil
end

local function apply(label: any)
	if label:FindFirstAncestor("Roulette") then
		return
	end
	local look = TextInk.decide("#" .. label.TextColor3:ToHex(), fillOf(label), label.TextSize)
	if look.text then
		label.TextColor3 = Color3.fromHex(look.text)
	end
	if look.weight then
		local face, weight = label.FontFace, (Enum.FontWeight :: any)[look.weight]
		if face.Weight ~= weight then
			label.FontFace = Font.new(face.Family, weight, face.Style)
		end
	end
	if look.outline == nil then
		return
	end
	local stroke: UIStroke? = nil
	for _, s in label:GetChildren() do
		if s:IsA("UIStroke") and s.ApplyStrokeMode == Enum.ApplyStrokeMode.Contextual then
			stroke = s
		end
	end
	label.TextStrokeTransparency = 1
	if look.outline == 0 then
		if stroke then
			stroke.Enabled = false
		end
		return
	end
	if not stroke then
		local made = Instance.new("UIStroke")
		made.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		made.Parent = label
		stroke = made
	end
	local s = stroke :: UIStroke
	s.Enabled, s.Color = true, Color3.fromHex("#1e223c")
	s.Thickness = look.outline :: number
end

local function watch(d: Instance)
	if TEXT[d.ClassName] then
		local label = d :: any
		task.defer(apply, label) -- after the builder has set its colours
		label:GetPropertyChangedSignal("TextColor3"):Connect(function()
			apply(label)
		end)
	end
end

function Ink.mount(playerGui: Instance)
	local function screen(gui: Instance)
		if not gui:IsA("ScreenGui") or SKIP[gui.Name] then
			return
		end
		for _, d in gui:GetDescendants() do
			watch(d)
		end
		gui.DescendantAdded:Connect(watch)
	end
	for _, gui in playerGui:GetChildren() do
		screen(gui)
	end
	playerGui.ChildAdded:Connect(screen)
end

return Ink
