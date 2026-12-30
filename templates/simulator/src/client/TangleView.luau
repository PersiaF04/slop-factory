--!strict
-- Tangle duel duelBar (#852 G): on TangleSync "start" a marker swings across a bar on the
-- server clock (TangleDuel.marker, the server's own maths); one tap sends TangleTap and
-- freezes the marker where you tapped; "over" names the winner. The server judges the tap.
-- Moved out of init.client.luau (#1756 split): init mounts it with env.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Actions = require(ReplicatedStorage.Framework.device.Actions)
local Feedback = require(ReplicatedStorage.Framework.Feedback)
local Config = require(ReplicatedStorage.Simulator.Config)
local Rules = require(ReplicatedStorage.Simulator.Rules)
local Slots = require(ReplicatedStorage.Simulator.Slots)
local TangleDuel = require(ReplicatedStorage.Simulator.TangleDuel)
local TangleDuelHud = require(script.Parent.ui.TangleDuelHud)

local TangleView = {}

-- The duel bar and its marker on the Game layer (named TangleBar, the tutor's aim), dark-shaded
-- with the accent centre band.
function TangleView.bar(env: any): (TextButton, Frame)
	local make = env.make
	local duelBar = make(
		"TextButton",
		{ Name = "TangleBar", Text = "", AutoButtonColor = false, Visible = false },
		env.layers.get("Game"),
		Slots.tangleBar
	)
	duelBar.BackgroundColor3 = env.shade
	make("UICorner", { CornerRadius = UDim.new(0, 16) }, duelBar)
	make("UIStroke", { Thickness = 4 }, duelBar)
	-- The bar is the touch target: a 44 pt floor (AGENTS Devices). In init the file-wide
	-- device check counted another button's floor for it; on its own it needs its own.
	make("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, duelBar)
	local centre = make("Frame", { BackgroundColor3 = Color3.fromHex(env.theme.accent) }, duelBar)
	centre.AnchorPoint, centre.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5) -- device-check: ignore (inside the bar)
	centre.Size = UDim2.fromScale(0.16, 0.8) -- device-check: ignore (inside a slot-placed bar)
	local marker = make("Frame", { BackgroundColor3 = Color3.new(1, 1, 1) }, duelBar)
	marker.AnchorPoint, marker.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.03, 1.1) -- device-check: ignore
	return duelBar, marker
end

-- The versus strip, countdown, end burst and result card over the bar (ui/TangleDuelHud on
-- TangleSync). The card is MinigameResult's shared one (env.resultCard): a player duel has
-- no hub session, so its Again/Leave only fold the card away.
function TangleView.hud(env: any, duelBar: any)
	local Framework = ReplicatedStorage.Framework
	local device = require(Framework.device.Device).read()
	return TangleDuelHud.mount({
		rbx = env.rbx,
		theme = require(ReplicatedStorage.Simulator.Theme),
		Fit = require(Framework.device.Fit),
		bar = duelBar,
		layer = env.layers.get("Game"),
		countSlot = Slots.tangleCount,
		phone = device.smallScreen,
		currency = Config.train.currency,
		card = env.resultCard,
		intents = { again = function() end, leave = function() end },
		burst = function(won: boolean, breeze: number)
			Feedback.play(env.gui, "Tangle", if won then "wow" else "fail", {
				target = duelBar,
				amount = if won then breeze else nil,
				settings = env.settings(),
				lowEnd = device.lowEnd,
			})
		end,
	})
end

function TangleView.mount(env: any)
	if not Config.tangle then
		return
	end
	local remotes, player, note = env.remotes, env.player, env.note
	local tangleSync = remotes:WaitForChild("TangleSync") :: RemoteEvent
	local tapRemote = remotes:WaitForChild("TangleTap") :: RemoteEvent
	local text = Rules.TANGLE_TEXT
	local duelBar, marker = TangleView.bar(env)
	local hud = TangleView.hud(env, duelBar)
	local started: number?, tapped, period = nil, false, Config.tangle.period
	local function tap()
		if started and not tapped then
			tapped = true
			tapRemote:FireServer()
			hud.tapped()
		end
	end
	-- Bound only while a duel is open, like the race steering keys, so F and ButtonR2 stay free
	-- the rest of the time. The bar itself is the touch target.
	local function tapKeys(on: boolean)
		if not on then
			Actions.unbind(ContextActionService, "TangleTap")
			return
		end
		Actions.bind(ContextActionService, "TangleTap", {
			title = text.tap,
			keyboard = { Enum.KeyCode.F },
			gamepad = { Enum.KeyCode.ButtonR2 },
			menu = true,
		}, function(state)
			if state == Enum.UserInputState.Begin then
				tap()
			end
		end)
	end
	local function close()
		started, duelBar.Visible = nil, false
		tapKeys(false)
		hud.clear()
		note("tangle", nil)
	end
	duelBar.Activated:Connect(tap)
	game:GetService("RunService").RenderStepped:Connect(function()
		if started then
			local t = workspace:GetServerTimeNow() - started
			hud.step(Config.tangle.window - t)
			if not tapped then
				if t > Config.tangle.window then
					close()
					return
				end
				marker.Position = UDim2.fromScale(TangleDuel.marker({ period = period }, t), 0.5) -- device-check: ignore (inside the bar)
			end
		end
	end)
	tangleSync.OnClientEvent:Connect(function(state)
		if state.state == "start" then
			local rival = Players:GetPlayerByUserId(state.with)
			started, tapped, duelBar.Visible = state.start, false, true
			period = state.period or Config.tangle.period
			tapKeys(true)
			hud.duel({
				rival = rival and rival.DisplayName,
				window = Config.tangle.window,
				guided = state.with == 0, -- the practice coach has no UserId
			})
			note(
				"tangle",
				string.format(text.start, if rival then rival.DisplayName else "?")
					.. " "
					.. text.tap
			)
		elseif state.state == "over" then
			hud.result({
				won = if state.winner == nil then nil else state.winner == player.UserId,
				breeze = state.breeze,
			})
			close()
			local winner = state.winner and Players:GetPlayerByUserId(state.winner)
			local line = if state.winner == player.UserId
				then string.format(text.won, math.floor(state.breeze or 0))
				elseif state.winner then string.format(
					text.lost,
					if winner then winner.DisplayName else "?"
				)
				else text.tie
			note("tangle", line, nil, 4)
		end
	end)
	require(script.Parent.TangleTutor).mount(env, remotes)
end

return TangleView
