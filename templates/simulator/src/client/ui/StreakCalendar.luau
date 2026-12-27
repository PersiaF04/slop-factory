--!strict
-- The Daily card's streak calendar (#1183): the week as a timeline (TicketArt). Claimed days
-- carry a tick that pops in on the claim, the track fills to today, whose circle pulses and claims on a tap
-- (touch, mouse or pad), day 7 is the big prize, the flame says the streak is protected, and
-- a countdown runs to the next ticket. The week comes from shared/StreakCalendar; the server
-- decides and pays every claim (ClaimStreak, no arguments). One 1 Hz loop, no per-frame work;
-- every tween goes through env.motion, so reduced motion snaps to the end state.
local Calendar = {}

export type Opts = {
	logic: any, -- ReplicatedStorage.Simulator.StreakCalendar
	art: any, -- client/ui/TicketArt
	theme: any, -- ReplicatedStorage.Simulator.Theme
	Font: any,
	abbreviate: (number) -> string, -- Rules.abbreviate
	phone: boolean?,
	now: () -> number, -- workspace:GetServerTimeNow
	shown: () -> boolean, -- the Daily card is open: only then does today's ticket pulse
	tap: (button: any, fn: () -> ()) -> (), -- Activated (touch, click, pad)
	claim: () -> (), -- fires ClaimStreak
	delay: (number, () -> ()) -> (), -- task.delay
	icon: (() -> any)?, -- a fresh reward-currency medallion Frame for a day's circle
}

function Calendar.new(env: any, opts: Opts)
	local motion, L, S, UDim2 = env.motion, opts.logic, opts.logic.STRINGS, env.rbx.UDim2
	local art = opts.art.new(env.rbx, { theme = opts.theme, Font = opts.Font, phone = opts.phone })
	local root = art.box("StreakCalendar", 0, 0, nil, nil)
	root.Size, root.AutomaticSize = UDim2.fromScale(1, 0), env.rbx.Enum.AutomaticSize.Y
	root:SetAttribute("OwnArt", true) -- the Daily card's dress() leaves this art alone
	art.list(root, false, 6)
	local header = art.box("Header", 0, 32, nil, root)
	header.Size = UDim2.new(1, 0, 0, 32)
	art.list(header, true, 6).HorizontalAlignment = env.rbx.Enum.HorizontalAlignment.Left
	local flame = art.flame(header)
	local status = art.label("Status", "label", 32, header)
	status.Size, status.TextXAlignment = UDim2.new(1, -34, 1, 0), env.rbx.Enum.TextXAlignment.Left
	-- The circles' centre: under the 18 px day label and the list's 3 px gap.
	local track = art.track(root, 21 + opts.art.BIG / 2)
	track.root.LayoutOrder = 1
	local countdown = art.label("Countdown", "number", 26, root)
	countdown.LayoutOrder = 2 -- under the timeline

	local tickets: { any } = {}
	local view: any = { ready = false, day = 0, rewards = {} }
	local function ticket(k: number, big: boolean): any
		local icon = if opts.icon and not big then opts.icon() else nil
		local tk = art.ticket(k, big, S.claimed, track.nodes, icon)
		opts.tap(tk.hit, function()
			if tk.state == "today" and not tk.asked then
				tk.asked = true -- one ask per sync; the server answers with a fresh view
				opts.claim()
			end
		end)
		motion.press(tk.hit)
		return tk
	end
	local function render(next: any)
		view = next
		art.light(flame, L.protected(view))
		status.Text = if view.freezes == nil then S.protected else `{S.freezes}: {view.freezes}`
		local reach = 1
		for k, t in L.tickets(view) do
			if t.state == "claimed" or t.state == "today" then
				reach = k -- the fill runs to today, or the last claimed day
			end
			local tk = tickets[k] or ticket(k, t.big)
			tickets[k] = tk
			local was = tk.state
			tk.state, tk.asked = t.state, false
			local foot = if t.state == "today" then S.claim elseif t.big then S.bigPrize else ""
			art.paint(tk, t.state, t.big, foot)
			tk.day.Text, tk.reward.Text = `{S.day} {t.day}`, opts.abbreviate(t.reward)
			if was == "today" and t.state == "claimed" then
				local scale = motion.scaleOf(tk.stamp) -- the stamp slams down onto the ticket
				scale.Scale = 1.6
				motion.tween(scale, "open", { Scale = 1 })
			end
		end
		art.progress(track, reach)
	end

	local beat = 0
	local function tick()
		local rolled = L.rolled(view, opts.now())
		if rolled ~= view then
			render(rolled)
		end
		local left = L.clock(L.remaining(view, opts.now()))
		countdown.Text = if view.ready
			then S.ready
			elseif (view.nextAt or 0) > 0 then `{S.nextIn} {left}`
			else "" -- not synced yet
		beat += 1
		for _, tk in tickets do
			if tk.state == "today" and beat % 2 == 0 and opts.shown() then
				motion.scale(tk.hit, "pulse")
			end
		end
		opts.delay(1, tick)
	end
	render(view)
	tick()

	-- The Daily card lives for the session (its ScreenGui never resets), so the loop does too.
	return { root = root, tickets = tickets, set = render }
end

return Calendar
