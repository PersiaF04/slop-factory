--!strict
-- Patchwork Climb's checkpoint toast and fall cover (#1756): every newly taken Step pops a
-- paper chip under the pip strip with the run's counter ("Stage 4/21"), tucked away by its
-- own clock; the Sync's `ended = "fell"` inks the Transition layer until respawn() — wired
-- to CharacterAdded — lifts it, and a rising Falls count covers the same way. Lite /
-- reduced motion hard-cuts the cover (Motion's enabled gate); the chip still pops, as UI
-- tweens do. render(state) is the ObbySync push: every number is the server's.
local ObbyToast = {}

ObbyToast.SECONDS = 1.6 -- the checkpoint chip's read time before it tucks away

function ObbyToast.mount(d: any)
	local rbx, Theme, tokens = d.rbx, d.Theme, d.tokens
	local UDim2, hex = rbx.UDim2, rbx.Color3.fromHex
	local function new(class: string, props: { [string]: any }, parent: any): any
		local inst = rbx.Instance.new(class)
		for k, v in props do
			inst[k] = v
		end
		inst.Parent = parent
		return inst
	end

	-- A kraft pill under the pips, house style (WurmWarn's breach chip shape).
	local chip = new("Frame", {
		Name = "ObbyToast",
		BackgroundColor3 = hex(tokens.kraft),
		Visible = false,
	}, d.layer)
	d.Fit.apply(chip, d.slot)
	new("UICorner", { CornerRadius = rbx.UDim.new(0.5, 0) }, chip)
	new("UIStroke", { Color = hex(tokens.ink), Thickness = Theme.stroke.regular }, chip)
	local words = new("TextLabel", {
		Name = "Text",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		FontFace = Theme.font("label", rbx.Font, rbx.Enum),
		TextSize = Theme.size("label", d.phone),
		TextColor3 = hex(Theme.textOn(tokens, "kraft")),
	}, chip)

	-- The fall cover: a full-bleed ink sheet on the Transition layer.
	local ink = new("Frame", {
		Name = "ObbyInk",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = hex(tokens.ink),
		BackgroundTransparency = 1,
		Visible = false,
	}, d.cover)

	local toastGen, inkGen, inked = 0, 0, false
	local lastCp, lastDeaths = 0, 0
	-- Fade the ink sheet to `goal` (0 covers, 1 lifts); Lite / reduced motion hard-cuts.
	local function inkTo(goal: number)
		inkGen += 1
		local mine = inkGen
		inked, ink.Visible = goal == 0, true
		local tween
		if d.motion.enabled() then
			tween = d.motion.tween(ink, "fade", { BackgroundTransparency = goal })
		else
			ink.BackgroundTransparency = goal
		end
		if goal ~= 1 then
			return
		end
		local function gone()
			if inkGen == mine then -- a newer cover owns the sheet now
				ink.Visible = false
			end
		end
		if tween then
			tween.Completed:Once(gone)
		else
			gone()
		end
	end

	local api = { root = chip }
	function api.render(state: any)
		local hud = state and state.hud
		if hud == nil then
			chip.Visible, lastCp, lastDeaths = false, 0, 0
			if state and state.ended == "fell" then
				inkTo(0) -- a fall inks the screen until the respawn
			end
			return
		end
		if inked then
			inkTo(1) -- a run back while still inked: its respawn never reached us
		end
		if (hud.deaths or 0) > lastDeaths then
			inkTo(0) -- a mid-run death covers the way the fall-out does
		end
		lastDeaths = hud.deaths or 0
		if hud.checkpoint > lastCp then
			toastGen += 1
			local mine = toastGen
			words.Text = string.format(d.text.counter, hud.checkpoint, hud.of)
			chip.Visible = true
			d.motion.scale(chip, "pulse") -- the same pop a taken pip gets
			d.delay(ObbyToast.SECONDS, function()
				if toastGen == mine then -- a newer checkpoint owns the chip now
					chip.Visible = false
				end
			end)
		end
		lastCp = hud.checkpoint
	end
	function api.respawn() -- CharacterAdded: the new character lifts the ink
		inkTo(1)
	end
	return api
end

-- The live game's side: Theme/Slots/MinigameSession from ReplicatedStorage, both layers.
function ObbyToast.roblox(env: any): any
	local RS = game:GetService("ReplicatedStorage")
	local Sim, Framework = RS.Simulator, RS.Framework
	local Theme: any, Slots = require(Sim.Theme), require(Sim.Slots)
	return {
		rbx = env.rbx,
		Theme = Theme,
		tokens = Theme.base,
		motion = env.motion,
		phone = require(Framework.device.Device).read().smallScreen,
		Fit = require(Framework.device.Fit),
		layer = env.layers.get("Game"),
		cover = env.layers.get("Transition"),
		slot = Slots.obbyToast,
		text = require(Sim.MinigameSession).TEXT,
		delay = task.delay,
	}
end

return ObbyToast
