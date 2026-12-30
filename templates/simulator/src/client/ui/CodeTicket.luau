--!strict
-- CodeTicket (#1211): the Codes panel's paper ticket: an accent stub with the codes medallion,
-- a tear line, the code box (a TextBox, so pasted codes land and tidy as they arrive) and
-- Redeem. The reply (CodeDesk.verdict) slams a rubber stamp on it, green Redeemed with
-- confetti into the medallion or red Void with a box shake, and the line says why; a paid
-- code goes to `redeemed` for the stub strip (ui/CodeStubs). One request at a time; the
-- server decides rewards.
-- `bind(inst, signal, fn)` connects a signal ("Text" is the box's) and returns a disconnect.
local IconArt = require("./IconArt")
local PaperKit = require("./PaperKit")

local CodeTicket = {}

CodeTicket.CONFETTI = 6 -- paper discs a redeemed code flies in (FxPool caps coins at 8)
CodeTicket.TILT = -12 -- the stamp's slant in degrees
-- The fail shake: an 8 px kick on an underdamped spring wobbles the box side to side.
CodeTicket.SHAKE = table.freeze({ kick = 8, damping = 0.35, hz = 10 })

export type Options = {
	desk: any, -- shared/CodeDesk
	config: any,
	icons: any, -- shared/Icons
	bind: (inst: any, signal: string, fn: (...any) -> ()) -> () -> (), -- returns a disconnect
	redeem: (code: string) -> any, -- RedeemCode:InvokeServer, pcall'd: the reply, or nil
	redeemed: (code: string) -> (), -- a paid code, for the redeemed stub strip
	spawn: (fn: () -> ()) -> (),
}

-- The stamp's ink for a verdict tone: the tone deepened toward ink, so it reads on paper.
function CodeTicket.ink(theme: any, tone: string): string
	return theme.mix(theme.base[tone], theme.base.ink, 0.35)
end

-- env: rbx, theme, motion, fx and phone, as init.client's env carries them.
function CodeTicket.new(env: any, o: Options)
	local r, theme, motion, desk = env.rbx, env.theme, env.motion, o.desk
	local T, K, UDim2, Vector2 = desk.TEXT, theme.base, r.UDim2, r.Vector2
	local k = PaperKit.new({ rbx = r, theme = theme, phone = env.phone })
	local drops: { () -> () } = {}
	local function rim(gui: any, weight: number): any -- Border mode: a TextBox's text stays clean
		local s = r.Instance.new("UIStroke")
		s.ApplyStrokeMode, s.Thickness = r.Enum.ApplyStrokeMode.Border, weight
		s.Color, s.Parent = k.hex(K.ink), gui
		return s
	end
	local function words(gui: any, role: string, surface: string)
		gui.TextColor3, gui.TextWrapped = k.hex(theme.textOn(K, surface)), true
		local floor = r.Instance.new("UITextSizeConstraint")
		floor.MinTextSize, floor.Parent = theme.size(role, true), gui -- never below 14
	end

	local frame = k.box(nil, K.paper, theme.radius.large, theme.stroke.regular)
	frame.Name, frame.Size = "CodeTicket", UDim2.fromScale(1, 0.5)
	local stub = k.box(frame, K.accent, theme.radius.large, theme.stroke.regular)
	stub.Name, stub.Size = "Stub", UDim2.fromScale(0.22, 1)
	local medal = IconArt.new({ rbx = r, motion = motion, theme = theme }, o.icons.ART.codes)
	k.square(medal.frame, 0.5, 0.5, 0.5)
	medal.frame.Parent = stub
	for i = 1, 5 do -- the tear line between the stub and the ticket
		k.square(k.box(frame, K.kraft, -1), 0.07, 0.22, i / 6)
	end
	local box = k.label(frame, "number", K.ink, "TextBox")
	box.Name, box.Text, box.PlaceholderText, box.ClearTextOnFocus = "Box", "", T.box, false
	box.BackgroundTransparency, box.BackgroundColor3 = 0, k.hex(K.chalk)
	box.PlaceholderColor3 = k.hex(theme.mix(K.ink, K.chalk, 0.45))
	box.Size = UDim2.fromScale(0.7, 0.36)
	k.at(box, 0, 0, 0.26, 0, 0.1, 0)
	k.corner(box, theme.radius.small)
	rim(box, theme.stroke.regular)
	words(box, "number", "chalk")
	local go = k.label(frame, "label", K.chalk, "TextButton")
	go.Name, go.Text, go.AutoButtonColor = "Redeem", T.redeem, false
	go.BackgroundTransparency, go.BackgroundColor3 = 0, k.hex(K.buy)
	go.Size = UDim2.fromScale(0.36, 0.32)
	k.at(go, 1, 1, 0.96, 0, 0.9, 0)
	k.corner(go, theme.radius.small)
	rim(go, theme.stroke.regular)
	words(go, "label", "buy")
	local floor = r.Instance.new("UISizeConstraint")
	floor.MinSize, floor.Parent = Vector2.new(44, 44), go
	table.insert(drops, motion.press(go))
	local line = k.label(frame, "body", K.ink)
	line.Name, line.Text, line.Size = "Line", T.hint, UDim2.fromScale(0.32, 0.36)
	line.TextXAlignment = r.Enum.TextXAlignment.Left
	k.at(line, 0, 1, 0.26, 0, 0.9, 0)
	words(line, "body", "paper")

	local stamp = k.label(frame, "heading", K.close)
	stamp.Name, stamp.Visible, stamp.Rotation, stamp.ZIndex = "Stamp", false, CodeTicket.TILT, 3
	stamp.Size = UDim2.fromScale(0.5, 0.36)
	k.at(stamp, 0.5, 0.5, 0.6, 0, 0.5, 0)
	k.corner(stamp, theme.radius.small)
	local ink = rim(stamp, theme.stroke.bold)

	-- A refusal shakes the code box side to side (ComboMeter's spring idiom): under gated
	-- motion `set` snaps straight back to the box's slot, so it can never rest offset.
	local at = box.Position
	local shake = motion.spring(0, function(x: number)
		box.Position = at + UDim2.fromOffset(x, 0) -- device-check: ignore (the fail shake offsets the slot-placed box)
	end, CodeTicket.SHAKE.damping, CodeTicket.SHAKE.hz)
	local function rejected()
		medal.wobble()
		shake.snap(CodeTicket.SHAKE.kick)
		shake.set(0)
	end

	local busy = false
	local function slam(v: any) -- the stamp lands on Motion's open (0.85 -> 1; at once if reduced)
		local tone = k.hex(CodeTicket.ink(theme, v.tone))
		stamp.Text = if v.ok then T.stampOk else T.stampNo
		stamp.TextColor3, ink.Color, stamp.Visible = tone, tone, true
		motion.open(stamp)
		if not v.ok then
			rejected()
			return
		end
		motion.scale(frame, "pulse")
		local fx = env.fx
		fx.coins(fx.centre(stamp), fx.centre(medal.frame), {
			count = CodeTicket.CONFETTI,
			disc = K.premium,
			done = medal.bump,
		})
	end
	local function submit()
		local code = desk.clean(box.Text)
		if busy then
			return
		elseif code == "" then
			line.Text = T.hint
			rejected()
			return
		end
		busy, line.Text, stamp.Visible = true, T.wait, false
		o.spawn(function()
			local v = desk.verdict(o.redeem(code))
			local prize = v.ok and desk.prize(o.config, v.reward)
			busy, line.Text = false, if prize then `{v.text} {prize}` else v.text
			if v.ok then
				box.Text = ""
				o.redeemed(code)
			end
			slam(v)
		end)
	end
	local function on(gui: any, signal: string, fn: (...any) -> ())
		table.insert(drops, o.bind(gui, signal, fn))
	end
	on(go, "Activated", submit)
	on(box, "FocusLost", function(enter: boolean)
		if enter then
			submit()
		end
	end)
	on(box, "Text", function() -- the box keeps the tidy, capped form as you type
		local tidy = desk.clean(box.Text)
		if tidy ~= box.Text then
			box.Text, box.CursorPosition = tidy, #tidy + 1
		end
	end)
	local function destroy()
		for _, drop in drops do
			drop()
		end
		shake.stop() -- a shake mid-wobble holds a render-step hook
		frame:Destroy()
	end
	return { frame = frame, box = box, submit = submit, destroy = destroy }
end

return table.freeze(CodeTicket)
