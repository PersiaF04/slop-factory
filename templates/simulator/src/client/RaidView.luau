--!strict
-- The Patchwork raid HUD's mount (#1189): RaidBar (the Iron Sovereign's health and clock) with
-- RaidParty in its strip on the HUD layer, and RaidCard (victory / defeat) on the Game layer,
-- all fed by the server's RaidSync. The clock ticks between syncs on the shared server clock;
-- every number is the server's. init.client.luau only requires and mounts this.
local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RaidView = {}

function RaidView.mount(env: any, sync: RemoteEvent)
	local Sim, Framework = ReplicatedStorage.Simulator, ReplicatedStorage.Framework
	local Config: any, Rules, Slots = require(Sim.Config), require(Sim.Rules), require(Sim.Slots)
	local Actions = require(Framework.device.Actions)
	local Device, Theme = require(Framework.device.Device), require(Sim.Theme)
	local rbx = { Instance = Instance, UDim2 = UDim2, UDim = UDim, Vector2 = Vector2 }
	rbx.Color3, rbx.Enum, rbx.Font = Color3, Enum, Font
	rbx.NumberSequence, rbx.NumberSequenceKeypoint = NumberSequence, NumberSequenceKeypoint
	rbx.Rect, rbx.ColorSequence = Rect, ColorSequence -- PaperPanel's slice rect and gradient
	local d: any = { rbx = rbx, Theme = Theme, tokens = Theme.base, Hud = require(Sim.RaidHud) }
	d.motion, d.fx, d.Fit = env.motion, env.fx, require(Framework.device.Fit)
	d.phone, d.layer, d.slot = Device.read().smallScreen, env.layers.get("Game"), Slots.raidBoss
	d.win, d.fmt, d.delay = Config.event.raid.win, Rules.abbreviate, task.delay
	d.phases = require(Sim.RaidPhases)
	d.stacked = Device.read().preset == "phonePortrait"
	d.now = function()
		return workspace:GetServerTimeNow()
	end
	d.angle = function(): number? -- the raider's bearing round the deck in degrees, nil off it
		local keep = CollectionService:GetTagged("SovereignFortress")[1]
		local char = Players.LocalPlayer and Players.LocalPlayer.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not (keep and root) then
			return nil
		end
		local d3 = root.Position - keep:GetPivot().Position
		return (math.deg(math.atan2(d3.Z, d3.X)) + 360) % 360
	end
	local IconArt, Icons = require(script.Parent.ui.IconArt), require(Sim.Icons)
	d.icon = function(parent: any, phase: string) -- the MVP row's phase medallion, seated
		local icon = IconArt.new(
			{ rbx = rbx, motion = d.motion, theme = Theme, tokens = Theme.base },
			Icons.raid(phase)
		).frame
		icon.Parent = parent
		return icon
	end
	d.focus = function(button: GuiObject) -- a pad lands on Raid again
		if Device.read().gamepad then
			GuiService.SelectedObject = button
		end
	end
	local bar = require(script.Parent.ui.RaidBar).mount(d)
	do -- tap the boss bar to fold it to one line (Persia, 12-27: it was in the player's way)
		local root = d.layer:FindFirstChild("RaidBar")
		local cards = {}
		for _, c in root:GetChildren() do
			if c:IsA("Frame") then
				table.insert(cards, c)
			end
		end
		local card = cards[#cards] -- the face, over its kraft sheet
		local full, mini, saved = root.Size, false, {}
		local tap = Instance.new("TextButton")
		tap.Name, tap.Text, tap.BackgroundTransparency, tap.ZIndex = "Fold", "", 1, 50
		tap.Size, tap.Parent = UDim2.fromScale(1, 1), root
		local floor = Instance.new("UISizeConstraint")
		floor.MinSize, floor.Parent = Vector2.new(44, 44), tap -- a 44 pt tap, folded too
		tap.Activated:Connect(function()
			mini = not mini
			root.Size = if mini
				then UDim2.new(full.X.Scale, full.X.Offset, full.Y.Scale * 0.36, full.Y.Offset) -- device-check: ignore (its own slot, folded)
				else full
			for _, row in card:GetChildren() do
				if row:IsA("GuiObject") then
					if mini then -- only the name row (the boss and clock) stays, filling the strip
						saved[row] = { row.Visible, row.Size, row.Position }
						if row.Position.Y.Scale < 0.1 or row.Position.Y.Scale > 0.2 then
							row.Visible = false
						else
							row.Size = UDim2.new(row.Size.X.Scale, row.Size.X.Offset, 1, 0)
						end
					elseif saved[row] then
						row.Visible, row.Size, row.Position = table.unpack(saved[row])
					end
				end
			end
		end)
	end
	local party = require(script.Parent.ui.RaidParty).mount(d, bar.party)
	require(script.Parent.RaidTutor).mount(env, d) -- the first-hit coach and practice card
	-- The card rides the scaled Game box; its confetti stays on Panels, in screen pixels.
	d.sky, d.slot = env.layers.get("Panels"), Slots.raidCard
	d.hp, d.length = Config.event.raid.taps, Config.event.raid.length
	local remotes, card = ReplicatedStorage:WaitForChild("Remotes"), nil :: any
	local uses: any = { -- Go lands back on the raid deck; the first zone is the plaza's
		again = { "GoMinigame", "raid", Enum.KeyCode.Return, Enum.KeyCode.ButtonX },
		leave = { "EnterZone", Config.zones[1].id, Enum.KeyCode.Backspace, Enum.KeyCode.ButtonB },
	}
	local function act(name: string)
		card.hide();
		(remotes:WaitForChild(uses[name][1]) :: RemoteEvent):FireServer(uses[name][2])
	end
	d.shown = function(on: boolean) -- the pad and key shortcuts live only while the card is up
		for name, use in uses do
			Actions.unbind(ContextActionService, `Raid_{name}`)
			if on then -- `menu`: the card's own chips are the touch buttons
				local spec: any = { title = d.Hud.TEXT[name], menu = true }
				spec.keyboard, spec.gamepad = { use[3] }, { use[4] }
				Actions.bind(ContextActionService, `Raid_{name}`, spec, function(state)
					if state == Enum.UserInputState.Begin then
						act(name)
					end
				end)
			end
		end
	end
	card = require(script.Parent.ui.RaidCard).mount(d)
	for name in uses do
		card[name].Activated:Connect(function()
			act(name)
		end)
	end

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
