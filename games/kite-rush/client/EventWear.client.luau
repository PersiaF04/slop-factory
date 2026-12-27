-- Event wear (#981, #1017): a questline hat on every player's head and their event title floating
-- over it, from the EventHat and EventTitle attributes the server mirrors from the save. Both
-- hats are code-built and original: the Tempest's dented saucepan, and the Spice-Breeze's
-- futuristic desert mask with glowing blue eyes. Every client draws every player's.
local Players = game:GetService("Players")

local function piece(head, size, colour, offset, props)
	local p = Instance.new("Part")
	p.Name, p.Size, p.Color, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless =
		"EventWear", size, colour, false, false, false, true
	for k, v in props or {} do
		p[k] = v
	end
	p.CFrame = head.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1, weld.Parent = head, p, p
	p.Parent = head
	return p
end

local HATS = {
	saucepan = function(head)
		local steel, up = Color3.fromRGB(170, 175, 185), CFrame.Angles(0, 0, math.rad(90))
		piece(
			head,
			Vector3.new(0.9, 1.5, 1.5),
			steel,
			CFrame.new(0, 0.85, 0) * up,
			{ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Metal }
		)
		piece(
			head,
			Vector3.new(0.2, 0.25, 1.4),
			Color3.fromRGB(60, 45, 35),
			CFrame.new(0, 0.7, 1.3)
		)
	end,
	desert_mask = function(head)
		local mask = Color3.fromRGB(60, 52, 48)
		piece(
			head,
			Vector3.new(1.3, 0.8, 0.25),
			mask,
			CFrame.new(0, 0, -0.62),
			{ Material = Enum.Material.Metal }
		)
		piece(
			head,
			Vector3.new(1.4, 0.3, 1.4),
			Color3.fromRGB(160, 82, 45),
			CFrame.new(0, 0.55, 0),
			{ Material = Enum.Material.Fabric }
		)
		for _, x in { -0.28, 0.28 } do
			piece(
				head,
				Vector3.one * 0.22,
				Color3.fromRGB(80, 190, 255),
				CFrame.new(x, 0.12, -0.78),
				{ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon }
			)
		end
	end,
}

local function dress(player)
	local head = player.Character and player.Character:FindFirstChild("Head")
	if not head then
		return
	end
	for _, old in head:GetChildren() do
		if old.Name == "EventWear" or old.Name == "EventTitleTag" then
			old:Destroy()
		end
	end
	local hat = HATS[player:GetAttribute("EventHat") or ""]
	if hat then
		hat(head)
	end
	local title = player:GetAttribute("EventTitle")
	if title then
		local tag = Instance.new("BillboardGui")
		tag.Name, tag.Size, tag.StudsOffset =
			"EventTitleTag", UDim2.fromOffset(160, 28), Vector3.new(0, 4.2, 0)
		tag.MaxDistance = 80
		local label = Instance.new("TextLabel")
		label.Size, label.BackgroundTransparency, label.TextScaled = UDim2.fromScale(1, 1), 1, true
		label.Text, label.TextColor3, label.Font =
			title, Color3.fromRGB(255, 214, 120), Enum.Font.FredokaOne
		label.TextStrokeTransparency = 0.3
		local fit = Instance.new("UITextSizeConstraint")
		fit.MinTextSize, fit.MaxTextSize, fit.Parent = 14, 24, label
		label.Parent, tag.Parent = tag, head
	end
end

-- A head can stream in after its character (StreamingEnabled): dress on that arrival too.
local function hook(player, character)
	character.ChildAdded:Connect(function(child)
		if child.Name == "Head" then
			dress(player)
		end
	end)
	dress(player)
end
local function watch(player)
	player.CharacterAdded:Connect(function(character)
		hook(player, character)
	end)
	if player.Character then
		hook(player, player.Character)
	end
	player:GetAttributeChangedSignal("EventHat"):Connect(function()
		dress(player)
	end)
	player:GetAttributeChangedSignal("EventTitle"):Connect(function()
		dress(player)
	end)
	dress(player)
end
Players.PlayerAdded:Connect(watch)
for _, player in Players:GetPlayers() do
	watch(player)
end
