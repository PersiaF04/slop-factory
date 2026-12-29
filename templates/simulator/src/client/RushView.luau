-- Breeze Rush (#846): the round's scores show in Roblox's player list (a Rush column the
-- server adds), and RushSync brings a pop-up for everyone when it ends (bigger for the
-- winner). The countdown runs on the notice line.
-- Moved out of init.client.luau (#1756 split): init mounts it with env.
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
end

return RushView
