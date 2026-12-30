--!strict
-- Kite Dive's HUD (#1167): what the server says on DiveSync, shown. While diving, a meter under
-- the goal line (rings passed and studs/s, its fill the speed), DiveBand's altitude strip on
-- the right edge (its step feeds the window check) and DiveFlare's Open kite button, armed
-- only mid-dive and cued while the kite is inside the Perfect band. After the landing
-- DiveCard shows the result and the best-dive board. Every element sits at a Slots slot; text
-- comes from DiveScore.TEXT. Deps are injected so specs run it under Lune.
local DiveHud = {}

export type Deps = {
	spec: any,
	text: any, -- DiveScore.TEXT
	rbx: any, -- Instance, UDim, UDim2, Color3, Enum, Font
	slots: any,
	fit: (node: any, slot: any) -> (), -- Fit.apply
	layer: (name: string) -> any, -- env.layers.get
	motion: any, -- env.motion
	Theme: any, -- shared Theme (tokens, font, size)
	phone: () -> boolean,
	flight: any, -- DiveFlight
	top: number, -- Skydive.top: the speed that fills the meter
	sync: any, -- the DiveSync RemoteEvent
	button: any, -- DiveFlare
	band: any, -- DiveBand: the altitude strip; step(height) reports the flare window
	onFrame: (fn: () -> ()) -> () -> (), -- PreRender; returns a disconnect
	cue: (name: string) -> (), -- sfx.play
	delay: (seconds: number, fn: () -> ()) -> (),
	cameraFx: any, -- env.camera (CameraFx, #1142): punches and shakes, gated by Motion
	Paper: any, -- DivePaper
	Card: any, -- DiveCard; DiveCard.Deps ride along on these deps
	iconArt: any, -- client/ui/IconArt and shared/Icons, for DivePaper.badge (#1199)
	icons: any,
	Ring: any, -- client/ui/ComboRing on shared/ComboMeter (ringRules) and TweenService (tweens)
	ringRules: any,
	tweens: any,
}

DiveHud.WAIT = 2 -- seconds the "dive again in" line shows

function DiveHud.start(deps: Deps): any
	local rbx, text = deps.rbx, deps.text
	local UDim2 = rbx.UDim2 -- the device checks read the bare name
	local self, live: any = {}, nil

	local meter = deps.Paper.make(deps, "Frame", deps.layer("Game"), "ink")
	meter.Name, meter.Visible = "DiveMeter", false
	deps.fit(meter, deps.slots.diveMeter)
	local fill = deps.Paper.make(deps, "Frame", meter, "sky")
	fill.BackgroundTransparency, fill.Size = 0.5, UDim2.fromScale(0, 1)
	local reading = deps.Paper.make(deps, "TextLabel", meter)
	reading.Size, reading.ZIndex = UDim2.fromScale(1, 1), 2
	local card, button = deps.Card.new(deps), deps.button
	-- The glide medallion on the meter's end; its ring drains the pad's cooldown (#1199).
	local glide = deps.Paper.badge(deps, meter, { 0.7, 0.5, 0.5, 1.2 })
	local cool =
		deps.Ring.new(deps, { parent = glide.frame, theme = deps.Theme, rules = deps.ringRules })
	cool.frame.Visible = false

	local function frame()
		local speed, height = deps.flight.reading()
		reading.Text = if live.grade
			then live.grade
			else string.format(text.rings, live.rings, deps.spec.rings.count)
				.. " · "
				.. string.format(text.speed, math.floor(speed))
		fill.Size = UDim2.fromScale(math.clamp(speed / live.top, 0, 1), 1)
		button.cue(height ~= nil and deps.band.step(height) == "perfect")
	end

	local function finish()
		deps.flight.stop()
		if live then
			live.stop()
		end
		button.disarm()
		deps.band.hide()
		live, meter.Visible = nil, false
	end

	deps.sync.OnClientEvent:Connect(function(kind: string, payload: any)
		if kind == "start" then
			finish()
			deps.flight.start(payload)
			live = { rings = 0, top = deps.top, stop = deps.onFrame(frame) }
			meter.Visible = true
			deps.band.show(if payload.drop then payload.drop.y - payload.land.y else nil)
			card.hide()
			button.arm()
			deps.cue("newKite")
			deps.cameraFx.punch(6) -- the drop (CameraFx: skipped under reduced motion)
		elseif kind == "ring" and live then
			deps.flight.ring(payload)
			live.rings += 1
			deps.motion.scale(meter, "pulse")
			deps.cue("wheelTick")
			deps.cameraFx.punch(3)
		elseif kind == "flare" and live then
			deps.flight.flare()
			live.grade = text.grade[payload]
			button.disarm()
		elseif kind == "end" then
			finish()
			if not payload.cancelled then
				if not payload.tutorial then -- the guided run uses the shared ResultCard instead
					card.result(payload)
				end
				deps.cue(if payload.landed then "levelUp" else "needMore")
				deps.cameraFx.shake(if payload.landed then 0.6 else 0.3) -- the touchdown
			end
		elseif kind == "board" then
			card.board(payload)
		elseif kind == "wait" and not live then -- the jump pad is cooling down
			reading.Text, fill.Size = string.format(text.again, payload), UDim2.fromScale(0, 1)
			meter.Visible, cool.frame.Visible = true, true
			cool.drain(deps.spec.cooldown, payload / deps.spec.cooldown) -- the server's seconds left
			deps.delay(DiveHud.WAIT, function()
				meter.Visible, cool.frame.Visible = live ~= nil, false
				cool.stop()
			end)
		end
	end)
	return self
end

return DiveHud
