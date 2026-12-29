--!strict
-- DailyCard (#1756 U-DAILY): hub card for Daily Kite + Track of the Day; Theme tokens + 44pt targets.
local DailyCard = {}
function DailyCard.new(d: any)
	local rbx, Theme, Daily = d.rbx, d.Theme, d.DailyPick
	local tok, U2, Enum, UDim = d.tokens or Theme.base, rbx.UDim2, rbx.Enum, rbx.UDim
	local hex, phone, T, names, cur =
		rbx.Color3.fromHex, d.phone == true, Daily.TEXT, {}, nil :: any
	for _, r in (d.list and d.list.TEXT and d.list.TEXT.rows) or {} do
		names[r[1]] = r[2]
	end
	local function mk(class: string, p: any, name: string?): any
		local i = rbx.Instance.new(class)
		i.Name, i.Parent = name or class, p
		return i
	end
	local function box(p: any, r: number, w: number)
		mk("UICorner", p).CornerRadius = UDim.new(0, r)
		local s = mk("UIStroke", p)
		s.Color, s.Thickness = hex(tok.ink), w
	end
	local function lbl(p: any, n: string, role: string, bg: string, sz: any, pos: any): any
		local l = mk("TextLabel", p, n)
		l.Size, l.Position, l.BackgroundTransparency = sz, pos, 1
		l.FontFace, l.TextSize, l.TextColor3 =
			Theme.font(role, rbx.Font, Enum), Theme.size(role, phone), hex(Theme.textOn(tok, bg))
		l.TextXAlignment, l.TextTruncate = Enum.TextXAlignment.Left, Enum.TextTruncate.AtEnd
		mk("UITextSizeConstraint", l).MinTextSize = 14
		return l
	end
	local root = mk("Frame", d.parent, "DailyCard")
	root.Size, root.AutomaticSize, root.BackgroundColor3 =
		U2.fromScale(1, 0), Enum.AutomaticSize.Y, hex(tok.paper)
	box(root, Theme.radius.large, Theme.stroke.regular)
	local rl = mk("UIListLayout", root)
	rl.Padding, rl.SortOrder = UDim.new(0, 6), Enum.SortOrder.LayoutOrder
	local _ = d.Fit and d.slot and d.Fit.apply(root, d.slot)
	local head = mk("Frame", root, "Header")
	head.Size, head.BackgroundTransparency, head.LayoutOrder = U2.new(1, 0, 0, 26), 1, 1
	lbl(head, "Title", "heading", "paper", U2.fromScale(0.55, 1), U2.new()).Text = T.title
	local timer = lbl(head, "Reset", "label", "paper", U2.fromScale(0.45, 1), U2.fromScale(0.55, 0)) -- device-check: ignore (header)
	timer.TextXAlignment = Enum.TextXAlignment.Right
	local function makeRow(cfg: { any })
		local row = mk("Frame", root, cfg[1])
		row.Size, row.BackgroundColor3, row.LayoutOrder = U2.new(1, 0, 0, 72), hex(tok.sky), cfg[2]
		box(row, Theme.radius.small, Theme.stroke.hairline)
		lbl(row, "Kind", "label", "sky", U2.fromScale(0.65, 0.28), U2.fromScale(0.03, 0.06)).Text =
			cfg[3] -- device-check: ignore (row)
		local sub =
			lbl(row, "Sub", "body", "sky", U2.fromScale(0.65, 0.28), U2.fromScale(0.03, 0.36)) -- device-check: ignore (row)
		local best =
			lbl(row, "Best", "body", "sky", U2.fromScale(0.65, 0.28), U2.fromScale(0.03, 0.66)) -- device-check: ignore (row)
		local fn, on = cfg[5], cfg[5] ~= nil
		local bg, btn = if on then "accent" else "skyDeep", mk("TextButton", row, "Action")
		btn.Position, btn.Size, btn.Active, btn.AutoButtonColor =
			U2.fromScale(0.7, 0.16), U2.new(0.27, 0, 0, 44), on, on -- device-check: ignore (row)
		btn.BackgroundColor3, btn.TextColor3 = hex(tok[bg]), hex(Theme.textOn(tok, bg))
		btn.FontFace, btn.TextSize = Theme.font("label", rbx.Font, Enum), Theme.size("label", phone)
		btn.Text, btn.TextTransparency = if on then cfg[4] else T.soon, if on then 0 else 0.35
		box(btn, Theme.radius.small, Theme.stroke.regular)
		mk("UISizeConstraint", btn).MinSize = rbx.Vector2.new(44, 44)
		mk("UITextSizeConstraint", btn).MinTextSize = 14
		if on then
			local _ = d.motion and d.motion.press and d.motion.press(btn)
			local fire = function()
				local _ = cur and fn(cur[cfg[6]])
			end
			local _ = if d.tap then d.tap(btn, fire) else btn.Activated:Connect(fire)
		end
		return { row = row, sub = sub, best = best, btn = btn }
	end
	local kite = makeRow({ "DailyKite", 2, T.kite, T.play, d.onPlay, "level" })
	local track = makeRow({ "TrackOfTheDay", 3, T.track, T.race, d.onRace, "track" })
	local api = { root = root, timer = timer, kite = kite, track = track }
	function api.sync(now: number, opts: any?)
		local o = opts or {}
		cur = Daily.pick(o.day or Daily.dayKey(now), o.unlocked or d.unlocked, o.raceLevel)
		local lv = cur.level
		kite.sub.Text = string.format(T.lvl, lv.n, names[lv.type] or lv.type)
		kite.best.Text, track.sub.Text = Daily.line(o.kiteBest), cur.track.name
		track.best.Text = Daily.line(o.trackBest)
		timer.Text = string.format(T.reset, Daily.clock(Daily.resetAt(now)))
	end
	return api
end
function DailyCard.mount(env: any, o: { card: any, list: any, dev: any? })
	local RS = game:GetService("ReplicatedStorage")
	local sim = RS:WaitForChild("Simulator")
	local opts = { rbx = env.rbx, motion = env.motion, parent = o.list } :: any
	opts.phone = o.dev and o.dev.smallScreen
	opts.Theme = require(sim:WaitForChild("Theme") :: ModuleScript)
	opts.DailyPick = require(sim:WaitForChild("DailyPick") :: ModuleScript)
	opts.list = require(sim:WaitForChild("MinigameList") :: ModuleScript)
	opts.onRace = function() -- GoMinigame intent; Daily Kite Play stays stubbed until Atlas E2/E6
		local r = RS:WaitForChild("Remotes"):FindFirstChild("GoMinigame") :: RemoteEvent?
		if r then
			r:FireServer("race")
			o.card.Visible = false
		end
	end
	local card = DailyCard.new(opts)
	card.root.LayoutOrder = 0
	card.sync(workspace:GetServerTimeNow())
	task.spawn(function()
		while task.wait(1) do
			local _ = o.card.Visible and card.sync(workspace:GetServerTimeNow())
		end
	end)
	return card
end
return table.freeze(DailyCard)
