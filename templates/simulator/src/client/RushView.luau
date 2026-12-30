-- Breeze Rush (#846): the round's scores show in Roblox's player list (a Rush column the
-- server adds), and RushSync brings a pop-up for everyone when it ends (bigger for the
-- winner). The countdown runs on the notice line. The winner wears a crown while it lasts.
-- Moved out of init.client.luau (#1756 split): init mounts it with env.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Simulator.Config)
local Rules = require(ReplicatedStorage.Simulator.Rules)
local Slots = require(ReplicatedStorage.Simulator.Slots)

local RushView = {}

function RushView.mount(env: any)
	local make, gui, player, remotes, shade = env.make, env.gui, env.player, env.remotes, env.shade
	local rushWon = make("TextLabel", {
		TextScaled = true,
		TextWrapped = true,
		Visible = false,
	}, gui, Slots.toast)
	rushWon.BackgroundTransparency = 0
	rushWon.TextColor3 = Color3.new(1, 1, 1)
	make("UITextSizeConstraint", { MinTextSize = 14 }, rushWon)
	make("UICorner", { CornerRadius = UDim.new(0, 20) }, rushWon)
	make("UIStroke", { Thickness = 4 }, rushWon)

	local function refreshRush(payload: any)
		local won = payload.won
		if won then
			local event = Rules.rushEvent(Config)
			rushWon.Text = if won.name == player.Name
				then string.format(
					Rules.RUSH_TEXT.you,
					event.perk.name,
					math.ceil(event.perk.lasts / 60)
				)
				else string.format(
					Rules.RUSH_TEXT.won,
					won.name,
					Rules.abbreviate(won.total),
					Config.train.currency
				)
			rushWon.BackgroundColor3 = if won.name == player.Name
				then Color3.fromHex(env.theme.accent)
				else shade
			rushWon.Visible = true
			task.delay(4, function()
				rushWon.Visible = false
			end)
		end
	end
	remotes:WaitForChild("RushSync").OnClientEvent:Connect(refreshRush)

	-- The winner's aura (#846): while a player's RushAura attribute holds, a goofy gold crown
	-- floats over their head and it wobbles oversized. Every client sees the attribute, so the
	-- look follows rejoins and respawns; the x2 Breeze itself runs server-side on the save.
	local auraWear = {}
	local function wearAura(target: Player)
		if auraWear[target] then
			return
		end
		if (target:GetAttribute("RushAura") or 0) <= workspace:GetServerTimeNow() then
			return
		end
		auraWear[target] = true
		task.spawn(function()
			local character = target.Character or target.CharacterAdded:Wait()
			local head = character and character:WaitForChild("Head", 10)
			if not head then
				auraWear[target] = nil
				return
			end
			local gold = Color3.fromHex(env.theme.accent)
			local crown = Instance.new("BillboardGui")
			crown.Name, crown.AlwaysOnTop = "RushAura", true
			crown.Size, crown.StudsOffset = UDim2.new(2, 0, 1, 0), Vector3.new(0, 2.6, 0)
			crown.Adornee = head
			local band = Instance.new("Frame")
			band.Size, band.AnchorPoint = UDim2.new(0.8, 0, 0.3, 0), Vector2.new(0.5, 1)
			band.Position = UDim2.new(0.5, 0, 0.85, 0) -- device-check: ignore (inside a BillboardGui crown)
			band.BackgroundColor3, band.BorderSizePixel, band.Parent = gold, 0, crown
			for i = 1, 3 do
				local tip = Instance.new("Frame")
				tip.Size, tip.AnchorPoint = UDim2.new(0.2, 0, 0.42, 0), Vector2.new(0.5, 1)
				tip.Position = UDim2.new(0.14 + (i - 1) * 0.36, 0, 0.58, 0) -- device-check: ignore (inside a BillboardGui crown)
				tip.Rotation = (i - 2) * 16
				tip.BackgroundColor3, tip.BorderSizePixel = gold, 0
				local round = Instance.new("UICorner")
				round.CornerRadius, round.Parent = UDim.new(1, 0), tip
				tip.Parent = crown
			end
			crown.Parent = head
			local base, t = head.Size, 0
			while
				head.Parent
				and (target:GetAttribute("RushAura") or 0) > workspace:GetServerTimeNow()
			do
				t += 0.05
				head.Size = base * (1.5 + 0.25 * math.sin(t * 9)) -- oversized, wobbling
				task.wait(0.05)
			end
			if head.Parent then
				head.Size = base
			end
			crown:Destroy()
			auraWear[target] = nil
		end)
	end
	local function watchAura(target: Player)
		target:GetAttributeChangedSignal("RushAura"):Connect(function()
			wearAura(target)
		end)
		target.CharacterAdded:Connect(function()
			auraWear[target] = nil -- the old head's crown died with the character
			wearAura(target)
		end)
		wearAura(target) -- a rejoin lands mid-aura: the attribute is already set
	end
	Players.PlayerAdded:Connect(watchAura)
	for _, other in Players:GetPlayers() do
		watchAura(other)
	end
end

return RushView
