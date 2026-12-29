--!strict
-- RaceView (#1756 R2, #1862): mounts the R3 race HUD on the MinigameHub's race sync —
-- RaceHud's lobby/countdown/lap line over the pips and the overtake arrow, RaceBoost's
-- gust meter + BOOST + ring pops + the slipstream streak, and RaceCard on your result.
-- While racing, BOOST sits on the jump inputs (a bound action sinks Space/ButtonA from
-- the character's jump); Again / Leave ride MinigameIntent. The 3-2-1 and the lobby's
-- "Race in …" tick locally between the server's one-a-second pushes.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local RaceView = {}

function RaceView.mount(env: any, remotes: any, pad: BasePart?)
	local Sim, Framework = ReplicatedStorage.Simulator, ReplicatedStorage.Framework
	local S, player, cps: { Vector3 } = require(Sim.RaceTrack), Players.LocalPlayer, {}
	if pad then
		local track, origin = require(Sim.RaceTracks)[1], S.origin(pad, CFrame)
		for k = 1, S.CHECKPOINTS do
			local c = S.ring(track, k)
			cps[k] = origin * Vector3.new(c.x, c.y, c.z)
		end
	end
	local d: any = {
		rbx = env.rbx,
		theme = require(Sim.Theme),
		phone = require(Framework.device.Device).read().smallScreen,
		motion = env.motion,
		delay = task.delay,
		fit = require(Framework.device.Fit).apply,
		slots = require(Sim.Slots),
		layer = function(name: string)
			return env.layers.get(name)
		end,
		S = S,
		attr = function(name: string)
			return player:GetAttribute(name)
		end,
		ringAngle = function(k: number): number
			local target, cam = cps[k], workspace.CurrentCamera
			if not target or not cam then
				return 0
			end
			local r = cam.CFrame:PointToObjectSpace(target)
			return if r.X * r.X + r.Y * r.Y < 1e-4 and r.Z > 0
				then 180
				else math.deg(math.atan2(r.X, r.Y))
		end,
	}
	local Actions = require(Framework.device.Actions)
	local ui = script.Parent.ui
	d.pips = require(ui.RacePips).build
	local read = require(Framework.device.Device).read()
	d.touch, d.gamepad = read.touch, read.gamepad
	-- The key glyph shows off touch, read LIVE (#1902 round 6): PreferredInput
	-- remembers the last-used input at boot — a mount-time read can still say
	-- keyboard on a phone. RaceBoost re-reads at render and on the changed signal.
	local Device = require(Framework.device.Device)
	local input = game:GetService("UserInputService")
	d.glyphShown = function()
		return Device.read().preferred ~= "touch"
	end
	d.onGlyph = (input :: any):GetPropertyChangedSignal("PreferredInput")
	-- #1902 R7: BOOST places off the LIVE jump button (70-120 px by device), the
	-- strip row takes the device scale (tablet 1.7 over a 500 px short side, the
	-- layout standard's exception), and the card rides PaperPanel.
	local ThumbPad = require(Sim.ThumbPad)
	local playerGui = (Players.LocalPlayer :: any):WaitForChild("PlayerGui")
	d.jump = function()
		return ThumbPad.find(playerGui, ThumbPad.JUMP)
	end
	local Layout = require(Framework.device.Layout)
	d.scale = function()
		local cam = workspace.CurrentCamera
		local v = if cam then cam.ViewportSize else Vector2.new(720, 720)
		if d.touch and math.min(v.X, v.Y) > 500 then
			return 1.7
		end
		return math.max(1, Layout.scale(v))
	end
	d.close = require(Sim.Rules).HUD_TEXT.close
	local assets = (require(Sim.Config) :: any).assets
	d.paper = assets and assets.paperPanel
	local boost = remotes:WaitForChild("RaceBoost")
	local intent = remotes:WaitForChild("MinigameIntent")
	d.boost = function()
		boost:FireServer()
		if env.onRaceTutor then
			env.onRaceTutor("boost")
		end
	end
	local hud = require(ui.RaceHud).new(d)
	local meter = require(ui.RaceBoost).new(d)
	d.again = function()
		intent:FireServer("again")
	end
	d.leave = function()
		intent:FireServer("leave")
	end
	local card = require(ui.RaceCard).new(d)

	-- A bound action sinks its keys: while racing, BOOST takes Space and ButtonA from
	-- the character's own jump until the result lands.
	local bound = false
	local function bind(on: boolean)
		if on == bound then
			return
		end
		bound = on
		if not on then
			return Actions.unbind(ContextActionService, "RaceBoost")
		end
		Actions.bind(ContextActionService, "RaceBoost", {
			title = "BOOST", -- menu suppresses CAS's own button; the meter's chip is the touch target
			keyboard = { Enum.KeyCode.Space },
			gamepad = { Enum.KeyCode.ButtonA },
			menu = true,
		}, function(state)
			if state == Enum.UserInputState.Begin then
				d.boost()
			end
		end)
	end

	-- The sync pushes at most once a second; the lobby and the 3-2-1 tick locally.
	local phase, ready, countTo = nil, 0, 0
	local lap, nextCp = 1, 1
	-- The plaza HUD and menu icons hide for the whole session through PlazaHide
	-- (init.client), the rule every minigame shares; the race UI lives on Panels.
	remotes:WaitForChild("MinigameSync").OnClientEvent:Connect(function(state: any)
		if type(state) ~= "table" or state.id ~= "race" then
			return
		end
		phase = state.phase
		bind(phase == "racing")
		if state.countdown then
			ready, countTo = state.ready or 0, os.clock() + state.countdown
		end
		if phase == "lobby" or phase == "count" then
			hud.render({ phase = phase, left = countTo - os.clock(), ready = ready })
			meter.render(nil)
		elseif phase == "racing" then
			hud.render(state)
			meter.render(state)
			if state.lap ~= lap or state.next ~= nextCp then -- a checkpoint ring passed
				meter.ring()
			end
		end
		lap, nextCp = state.lap or lap, state.next or nextCp
		if state.result then
			hud.render(nil)
			meter.render(nil)
			card.result(state.result)
		else
			-- The card lives ONLY in the result phase (#1902 R7): left up it covered
			-- BOOST through the next race.
			card.hide()
			if phase == "closed" or phase == "result" then
				hud.render(nil)
				meter.render(nil)
			end
		end
	end)
	RunService.RenderStepped:Connect(function()
		hud.step(os.clock()) -- the next checkpoint's pip pulses
		meter.step(os.clock())
		if (phase == "lobby" or phase == "count") and countTo > os.clock() then
			hud.render({ phase = phase, left = countTo - os.clock(), ready = ready })
		end
	end)
	return {
		hud = hud,
		meter = meter,
		card = card,
		bound = function()
			return bound
		end,
	}
end

return RaceView
