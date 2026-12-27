--!strict
-- RarityCue (#1196): colour-blind cues on a rarity chip, so a tier never rests on colour alone:
-- shared/RarityCues' ink stripes (a Frame and stepped UIGradient per layer, under the chip's
-- text) and/or its paper-cut medallion (client/ui/IconArt) breaking the chip's left edge. Built
-- only once the saved setting is on, once per chip (a repaint to another rarity rebuilds).
-- Weak-keyed, so a rebuilt grid just forgets its old chips.
--
--   cues.stamp(tag, "Legendary", { icon = true }); cues.set(settings.rarityCues) -- each sync

local IconArt = require("./IconArt")

local RarityCue = {}

export type Env = {
	rbx: any, -- Instance/UDim2/UDim/Vector2/Color3/ColorSequence/NumberSequence/NumberSequenceKeypoint/Enum
	motion: any,
	theme: any,
	tokens: any?, -- Theme tokens for the medallion (IconArt): Theme.base by default
	rules: any, -- shared/RarityCues
	rarities: { { name: string } }, -- Config.collection.rarities, commonest first
}
export type Opts = { icon: boolean?, pattern: boolean?, radius: any? } -- radius: the chip's UDim

type Rec = { rarity: string, opts: Opts, built: { any }? }

function RarityCue.new(env: Env)
	local rbx, rules = env.rbx, env.rules
	local UDim2 = rbx.UDim2 -- device-check: ignore (the gate reads literal `UDim2.` after `=`)
	local ink = rbx.Color3.fromHex(env.theme.base.ink)
	local chips: { [any]: Rec } = setmetatable({}, { __mode = "k" }) :: any
	local on = false

	local function build(chip: any, rec: Rec)
		local cue, built = rules.cue(env.rarities, rec.rarity), {}
		if rec.opts.pattern ~= false then
			for _, layer in cue.layers do
				local stripes = rbx.Instance.new("Frame")
				stripes.Name, stripes.BorderSizePixel, stripes.ZIndex = "CuePattern", 0, 0
				stripes.Size = UDim2.fromScale(1, 1)
				stripes.BackgroundColor3 = ink
				stripes.BackgroundTransparency = chip.BackgroundTransparency -- a dim chip stays dim
				local corner = rbx.Instance.new("UICorner")
				corner.CornerRadius = rec.opts.radius or rbx.UDim.new(0, env.theme.radius.small)
				corner.Parent = stripes
				local keys = {}
				for _, k in layer.keys do
					table.insert(keys, rbx.NumberSequenceKeypoint.new(k[1], k[2]))
				end
				local gradient = rbx.Instance.new("UIGradient")
				gradient.Rotation, gradient.Transparency =
					layer.rotation, rbx.NumberSequence.new(keys)
				gradient.Parent = stripes
				stripes.Parent = chip
				table.insert(built, stripes)
			end
		end
		if rec.opts.icon then
			local medal = IconArt.new(env, cue.icon).frame
			medal.Name, medal.ZIndex = "CueIcon", 3
			medal.AnchorPoint = rbx.Vector2.new(0.75, 0.5) -- a quarter on the chip, over its padding
			medal.Position = UDim2.fromScale(0, 0.5) -- device-check: ignore (art on its chip)
			medal.Size = UDim2.fromScale(1.4, 1.4)
			medal.SizeConstraint = rbx.Enum.SizeConstraint.RelativeYY -- square on the chip's height
			medal.Parent = chip
			table.insert(built, medal)
		end
		rec.built = built
	end

	local cues = {}
	-- Marks `chip` as showing `rarity`; draws now when the setting is on.
	function cues.stamp(chip: any, rarity: string, opts: Opts?)
		local rec = chips[chip]
		if rec and rec.rarity == rarity then
			return
		end
		if rec and rec.built then
			for _, node in rec.built do
				node:Destroy()
			end
		end
		rec = { rarity = rarity, opts = opts or {} }
		chips[chip] = rec
		if on then
			build(chip, rec)
		end
	end
	-- The synced rarityCues setting: builds the chips it hasn't yet, hides or shows the rest.
	function cues.set(next: boolean)
		on = next == true
		for chip, rec in chips do
			if not rec.built and on and chip.Parent ~= nil then
				build(chip, rec)
			elseif rec.built then
				for _, node in rec.built do
					node.Visible = on
				end
			end
		end
	end
	return table.freeze(cues)
end

return table.freeze(RarityCue)
