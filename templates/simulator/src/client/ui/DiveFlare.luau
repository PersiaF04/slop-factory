--!strict
-- Kite Dive's Open kite button (#1167): where Train sits (Slots.diveFlare, clear of the touch
-- jump button), the touch target for the flare, with device/Actions binding Space or F and
-- ButtonA or ButtonR2 only while it is armed (free fall has no jump to lose). One press sends
-- the flare intent once a dive; the server grades it by its own height. It pulses as the kite
-- enters the Perfect band: a cue only. Deps are injected so specs run it under Lune.
local DiveFlare = {}

export type Deps = {
	rbx: any, -- Instance, Vector2, Enum
	text: any, -- DiveScore.TEXT
	slots: any,
	fit: (node: any, slot: any) -> (), -- Fit.apply
	layer: (name: string) -> any, -- env.layers.get
	motion: any, -- env.motion
	Actions: any, -- device/Actions
	cas: any, -- ContextActionService
	Paper: any, -- DivePaper
	iconArt: any, -- client/ui/IconArt and shared/Icons, for DivePaper.badge
	icons: any,
	flare: () -> (), -- fires DiveFlare
	cue: (name: string) -> (), -- sfx.play
}

function DiveFlare.new(deps: Deps)
	local rbx, Vector2 = deps.rbx, deps.rbx.Vector2 -- the device checks read the bare name
	local self, armed, cued = {}, false, false
	local button = deps.Paper.make(deps, "TextButton", deps.layer("Game"), "accent")
	button.Name, button.Visible, button.AutoButtonColor = "DiveFlare", false, false
	button.Text = deps.text.flare
	local floor = rbx.Instance.new("UISizeConstraint")
	floor.MinSize, floor.Parent = Vector2.new(44, 44), button
	deps.fit(button, deps.slots.diveFlare)
	deps.motion.press(button)
	-- The glide medallion pokes off the top-left corner, clear of the centred label (#1199).
	local glide = deps.Paper.badge(deps, button, { 0.3, 0.3, 0, 0.55 })

	function self.disarm()
		if armed then
			armed, button.Visible = false, false
			deps.Actions.unbind(deps.cas, "DiveFlare")
		end
	end

	local function press()
		if armed then
			self.disarm()
			deps.flare()
		end
	end
	button.Activated:Connect(press)

	-- A dive has started: show the button and bind the keys.
	function self.arm()
		self.disarm()
		armed, cued, button.Visible = true, false, true
		local key = rbx.Enum.KeyCode
		deps.Actions.bind(deps.cas, "DiveFlare", {
			title = deps.text.flare,
			keyboard = { key.Space, key.F },
			gamepad = { key.ButtonA, key.ButtonR2 },
			menu = true, -- the button is the touch target
		}, function(state)
			if state == rbx.Enum.UserInputState.Begin then
				press()
			end
		end)
	end

	-- Each frame: whether the kite is inside the Perfect band now; it pulses on the way in.
	function self.cue(inside: boolean)
		if inside and not cued and armed then
			deps.motion.scale(button, "pulse")
			glide.wobble()
			deps.cue("wheelTick")
		end
		cued = inside
	end
	return self
end

return DiveFlare
