--!strict
-- The event chip stack (#1188, part of the #1175 UI upgrade): Breeze Rush, Gust Hour and the
-- boost timers under the notice (Slots.chips), one paper chip each — the event's medallion, its
-- label and a ticking timer on a tag cut from the medallion's colour. Chips pop in and fold
-- away (Motion open/close), the tag turns red and the chip pulses once a second in its last
-- 30 s, and an upcoming event's chip is a fainter sheet. Every chip and icon is built once at
-- mount and reused; `show` only sets properties, once a second, from shared/EventChips.list.
--
--   local stack = ChipStack.mount({ rbx = env.rbx, motion = motion, theme = Theme,
--   	phone = small, art = EventChipArt, iconArt = IconArt, chipCard = ChipCard,
--   	count = Slots.chips.count,
--   	place = function(chip, i) chip.Parent = gui; Fit.apply(chip, Slots.chips, i) end })
--   stack.show(EventChips.list(state, Slots.chips.count))

local ChipStack = {}

ChipStack.FAINT = 0.3 -- an upcoming event's sheet shows the sky through it
ChipStack.OVERHANG = 1.3 -- the medallion overhangs its seat, breaking the chip's edge

function ChipStack.mount(d: any)
	local rbx, UDim2 = d.rbx, d.rbx.UDim2
	local function hex(token: string): any
		return rbx.Color3.fromHex(d.theme.base[token])
	end
	local icons = {}
	for id, art in d.art do -- one medallion per chip id: an id shows in at most one slot
		icons[id] = d.iconArt.new({ rbx = rbx, motion = d.motion, theme = d.theme }, art)
	end
	local slots = {}
	for i = 1, d.count do
		local s: any = d.chipCard.new(d, i)
		d.place(s.chip, i)
		slots[i] = s
	end
	local stack = { slots = slots }
	function stack.show(list: { any })
		for i, s in slots do
			local c = list[i]
			if not c then
				if s.id then
					s.id = nil
					d.motion.close(s.chip, function()
						s.chip.Visible = s.id ~= nil -- a chip that came back meanwhile stays
					end)
				end
				continue
			end
			local fresh = s.id ~= c.id
			if fresh then
				s.id = c.id
				local icon = icons[c.id]
				icon.frame.AnchorPoint = rbx.Vector2.new(0.5, 0.5)
				icon.frame.Position = UDim2.fromScale(0.5, 0.5) -- device-check: ignore (on its seat)
				icon.frame.Size = UDim2.fromScale(ChipStack.OVERHANG, ChipStack.OVERHANG)
				icon.frame.Parent = s.seat
				s.chip.Visible = true
				d.motion.open(s.chip)
				icon.bump()
			end
			local art = d.art[c.id]
			s.label.Text, s.timer.Text = c.label, c.timer
			local tone = if c.urgent then "close" elseif c.live then art.chit else "kraft"
			s.tag.BackgroundColor3 = hex(tone)
			s.timer.TextColor3 = hex(d.theme.textOn(d.theme.base, tone)) -- ink or chalk, whichever reads
			s.card.BackgroundTransparency = if c.live then 0 else ChipStack.FAINT
			s.rim.Color = hex(if c.urgent then "close" else "ink")
			if c.urgent and not fresh then
				d.motion.scale(s.chip, "pulse") -- a heartbeat each tick of the last 30 s
			end
		end
	end
	return table.freeze(stack)
end

return table.freeze(ChipStack)
