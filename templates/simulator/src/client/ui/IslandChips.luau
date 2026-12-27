--!strict
-- The AFK island's paper-craft chips (#1190, part of #1175): the earnings-rate chip (a breeze
-- medallion and "+60/min" from the server's AfkRate), the session timer chip (a clock medallion
-- and the visit's AfkElapsed) and a small Back button in the top-left corner. Display only:
-- every number is a server attribute and Back only sends the AfkBack intent. Built once, no
-- per-frame work.
--
--   local chips = IslandChips.mount(env, { gui = gui, fit = Fit.apply, slots = Slots, text = t })
--   chips.set(rate, elapsed)        -- on AfkRate / AfkElapsed changes
local IslandChips = {}

local IconArt = require("./IconArt")
local PaperKit = require("./PaperKit")

export type Env = {
	rbx: any, -- Instance/UDim2/UDim/Vector2/Color3/ColorSequence/Enum/Font
	theme: any, -- shared/Theme
	icons: any, -- shared/Icons
	clock: (number) -> string, -- shared/AfkChips.timer
	motion: any, -- client/ui/Motion
	phone: boolean,
	abbreviate: (number) -> string,
}

function IslandChips.mount(env: Env, o: any): any
	local r, T, motion = env.rbx, env.theme, env.motion
	local UDim2, K = r.UDim2, T.base
	local Vector2 = r.Vector2 -- the device check reads literal `Vector2.new`
	local k = PaperKit.new({ rbx = r, theme = T, phone = env.phone })
	local ink = T.textOn(K, "paper")
	local art = { rbx = r, motion = motion, theme = T }

	-- A paper pill on an offset kraft shadow, a medallion on its left, a number beside it.
	local function chip(parent: any, name: string, at: any?, icon: any): (any, any, any, any)
		local holder = k.box(parent)
		holder.Name, holder.Size = name, UDim2.fromScale(1, 1)
		if at then
			o.fit(holder, at)
		end
		local shadow = k.box(holder, K.kraft, -1)
		shadow.Name, shadow.Size = "Shadow", UDim2.fromScale(1, 1)
		k.at(shadow, 0, 0, 0, 0, 0.08, 0) -- the cut card's lift
		local face = k.box(holder, K.paper, -1, T.stroke.regular)
		face.Name, face.Size = "Face", UDim2.fromScale(1, 1)
		local medal = IconArt.new(art, icon)
		medal.frame.SizeConstraint = r.Enum.SizeConstraint.RelativeYY -- square, from the height
		medal.frame.Size = UDim2.fromScale(0.84, 0.84)
		k.at(medal.frame, 0, 0.5, 0, 4, 0.5, 0)
		medal.frame.Parent = face
		local label = k.label(face, "number", ink)
		label.Name, label.Size = "Value", UDim2.new(0.7, -6, 1, 0)
		label.TextXAlignment = r.Enum.TextXAlignment.Center
		k.at(label, 1, 0.5, 1, -6, 0.5, 0)
		return holder, face, label, medal
	end

	local icons = env.icons
	local rateChip, rateFace, rate = chip(o.gui, "Rate", o.slots.afkRate, icons.currency("Breeze"))
	local _, _, timer = chip(o.gui, "Timer", o.slots.afkClock, icons.ART.clock)

	-- Back: a pressable chip in the corner; the label reads "Back", the arrow says where.
	local back = r.Instance.new("TextButton")
	back.Name, back.Text, back.BackgroundTransparency, back.AutoButtonColor = "Back", "", 1, false
	o.fit(back, o.slots.afkBack)
	back.Parent = o.gui
	local floor = r.Instance.new("UISizeConstraint")
	floor.MinSize, floor.Parent = Vector2.new(44, 44), back
	local backArt, _, backLabel = chip(back, "Art", nil, icons.menu("back"))
	backLabel.Text = o.text.back
	motion.press(back, backArt)

	local chips = { back = back, rate = rateChip }
	function chips.set(perMinute: number, elapsed: number)
		rate.Text = string.format(o.text.rate, env.abbreviate(perMinute))
		rateFace.BackgroundColor3 =
			k.hex(if perMinute > 0 then K.paper else T.mix(K.paper, K.kraft, 0.4))
		timer.Text = env.clock(elapsed)
	end

	return chips
end

return table.freeze(IslandChips)
