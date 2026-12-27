--!strict
-- The Patchwork raid HUD's mount (#1189): RaidBar (the Iron Sovereign's health and clock) with
-- RaidParty in its strip on the HUD layer, and RaidCard (victory / defeat) on the Panels layer,
-- all fed by the server's RaidSync. The clock ticks between syncs on the shared server clock;
-- every number is the server's. init.client.luau only requires and mounts this.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RaidView = {}

function RaidView.mount(env: any, sync: RemoteEvent)
	local Sim, Framework = ReplicatedStorage.Simulator, ReplicatedStorage.Framework
	local Config: any, Rules, Slots = require(Sim.Config), require(Sim.Rules), require(Sim.Slots)
	local Device, Theme = require(Framework.device.Device), require(Sim.Theme)
	local rbx = { Instance = Instance, UDim2 = UDim2, UDim = UDim, Vector2 = Vector2 }
	rbx.Color3, rbx.Enum, rbx.Font = Color3, Enum, Font
	rbx.NumberSequence, rbx.NumberSequenceKeypoint = NumberSequence, NumberSequenceKeypoint
	local d: any = { rbx = rbx, Theme = Theme, tokens = Theme.base, Hud = require(Sim.RaidHud) }
	d.motion, d.fx, d.Fit = env.motion, env.fx, require(Framework.device.Fit)
	d.phone, d.layer, d.slot = Device.read().smallScreen, env.layers.get("HUD"), Slots.raidBoss
	d.win, d.fmt, d.delay = Config.event.raid.win, Rules.abbreviate, task.delay
	d.focus = function(button: GuiObject) -- a pad lands on OK
		if Device.read().gamepad then
			GuiService.SelectedObject = button
		end
	end
	local bar = require(script.Parent.ui.RaidBar).mount(d)
	local party = require(script.Parent.ui.RaidParty).mount(d, bar.party)
	d.layer, d.slot = env.layers.get("Panels"), Slots.raidCard
	local card = require(script.Parent.ui.RaidCard).mount(d)
	card.ok.Activated:Connect(card.hide)

	local last: any = nil
	sync.OnClientEvent:Connect(function(state: any)
		bar.set(state)
		party.set(state)
		-- The card once per result, and only for a raid this client watched (not on joining).
		if last and state and state.result and last.result ~= state.result then
			card.show(state)
		end
		last = state
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			local _, left = Rules.raid(Config, math.floor(workspace:GetServerTimeNow()))
			bar.clock(left)
		end
	end)
end

return RaidView
