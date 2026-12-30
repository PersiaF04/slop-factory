--!strict
-- TrioCard (#888): the Daily Trio under the Daily Picks: today's three minigame goals, the
-- three-rung ladder with one Claim, the reset clock and tomorrow's three (the reason to come
-- back). Draws the server's view (shared/DailyTrio.view, the Trio attribute); Claim sends ClaimTrio.
-- Theme tokens, Scale widths, 44pt targets and text never below 14, phone first.
local TrioCard = {}
local ALIAS = table.freeze({ catch = "gust" }) -- Starfall's result id vs its MinigameList row

function TrioCard.new(d: any)
	local rbx, Theme, R = d.rbx, d.Theme, d.DailyTrio
	local tok, U2, Enum, UDim, Vector2 =
		d.tokens or Theme.base, rbx.UDim2, rbx.Enum, rbx.UDim, rbx.Vector2
	local hex, phone, T, names = rbx.Color3.fromHex, d.phone == true, R.TEXT, {}
	for _, r in (d.list and d.list.TEXT and d.list.TEXT.rows) or {} do
		names[r[1]] = r[2]
	end
	local function name(id: string): string
		return names[id] or names[ALIAS[id] or ""] or id
	end
	local function mk(class: string, p: any, n: string?): any
		local i = rbx.Instance.new(class)
		i.Name, i.Parent = n or class, p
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
	local root = mk("Frame", d.parent, "TrioCard")
	root.Size, root.AutomaticSize, root.BackgroundColor3, root.Visible = -- hidden till sync
		U2.fromScale(1, 0), Enum.AutomaticSize.Y, hex(tok.paper), false
	box(root, Theme.radius.large, Theme.stroke.regular)
	local rl = mk("UIListLayout", root)
	rl.Padding, rl.SortOrder = UDim.new(0, 6), Enum.SortOrder.LayoutOrder
	local head = mk("Frame", root, "Header")
	head.Size, head.BackgroundTransparency, head.LayoutOrder = U2.new(1, 0, 0, 26), 1, 1
	lbl(head, "Title", "heading", "paper", U2.fromScale(0.45, 1), U2.new()).Text = T.title
	local timer = lbl(head, "Reset", "label", "paper", U2.fromScale(0.55, 1), U2.fromScale(0.45, 0))
	timer.TextXAlignment = Enum.TextXAlignment.Right
	local rows = {}
	for k = 1, 3 do
		local row = mk("Frame", root, `Slot{k}`)
		row.Size, row.LayoutOrder = U2.new(1, 0, 0, 44), 1 + k
		box(row, Theme.radius.small, Theme.stroke.hairline)
		local game = lbl(row, "Game", "label", "sky", U2.fromScale(0.5, 1), U2.fromScale(0.03, 0))
		local goal = lbl(row, "Goal", "body", "sky", U2.fromScale(0.44, 1), U2.fromScale(0.53, 0))
		goal.TextXAlignment = Enum.TextXAlignment.Right
		rows[k] = { row = row, game = game, goal = goal }
	end
	local btn = mk("TextButton", root, "Claim")
	btn.Size, btn.LayoutOrder = U2.new(1, 0, 0, 44), 5
	btn.FontFace, btn.TextSize = Theme.font("label", rbx.Font, Enum), Theme.size("label", phone)
	box(btn, Theme.radius.small, Theme.stroke.regular)
	mk("UISizeConstraint", btn).MinSize = Vector2.new(44, 44)
	mk("UITextSizeConstraint", btn).MinTextSize = 14
	local _ = d.motion and d.motion.press and d.motion.press(btn)
	local fire = function()
		local _ = btn.Active and d.onClaim and d.onClaim()
	end
	local _ = if d.tap then d.tap(btn, fire) else btn.Activated:Connect(fire)
	local soon = lbl(root, "Tomorrow", "body", "paper", U2.new(1, 0, 0, 24), U2.new())
	soon.LayoutOrder, soon.AutomaticSize = 6, Enum.AutomaticSize.Y -- wraps on a 390 px phone
	soon.TextWrapped, soon.TextTruncate = true, Enum.TextTruncate.None
	local api = { root = root, timer = timer, rows = rows, claim = btn, tomorrow = soon }
	local cur: any = nil
	function api.sync(view: any?, now: number)
		cur = view or cur
		local v = cur
		root.Visible = v ~= nil and #v.rows > 0
		if not v then
			return
		end
		for k, r in rows do
			local s = v.rows[k]
			r.row.Visible = s ~= nil
			if s then
				local bg = if s.done then "accent" else "sky"
				r.row.BackgroundColor3 = hex(tok[bg])
				r.game.TextColor3, r.goal.TextColor3 =
					hex(Theme.textOn(tok, bg)), hex(Theme.textOn(tok, bg))
				r.game.Text = name(s.id)
				local goal = if s.kind == "star" then T.star else string.format(T.play, s.n)
				r.goal.Text = if s.done
					then T.check
					else `{goal} · {string.format(T.got, s.got, s.n)}`
			end
		end
		local rung = if v.claimed < #v.rows then R.LADDER[v.claimed + 1] else nil
		local bg = if v.ready then "accent" else "skyDeep"
		btn.Active, btn.AutoButtonColor = v.ready, v.ready
		btn.BackgroundColor3, btn.TextColor3 = hex(tok[bg]), hex(Theme.textOn(tok, bg))
		btn.Text = T.done
		if rung then
			local ask = if v.ready then T.claim else string.format(T.rung, v.claimed + 1)
			btn.Text = `{ask} · {string.format(T.reward, rung.amount, rung.currency)}`
		end
		local next = {}
		for _, id in v.tomorrow or {} do
			table.insert(next, name(id))
		end
		soon.Text = string.format(T.tomorrow, table.concat(next, " · "))
		timer.Text = string.format(T.reset, R.clock(math.max(0, v.nextAt - now)))
	end
	return api
end

function TrioCard.mount(env: any, o: { card: any, list: any, dev: any? })
	local RS = game:GetService("ReplicatedStorage")
	local remotes = RS:WaitForChild("Remotes")
	local opts = { rbx = env.rbx, motion = env.motion, parent = o.list } :: any
	opts.phone = o.dev and o.dev.smallScreen
	opts.Theme = require(RS.Simulator.Theme) :: any
	opts.DailyTrio = require(RS.Simulator.DailyTrio) :: any
	opts.list = require(RS.Simulator.MinigameList) :: any
	opts.onClaim = function()
		local r = remotes:FindFirstChild("ClaimTrio") :: RemoteEvent?
		if r then
			r:FireServer()
		end
	end
	local card = TrioCard.new(opts)
	card.root.LayoutOrder, card.root.Visible = -1, false -- the day's to-do, above the grid
	local player, http = game:GetService("Players").LocalPlayer, game:GetService("HttpService")
	local last: any = nil
	local function read() -- the server mirrors DailyTrio.view to the Trio attribute as JSON
		local raw = player:GetAttribute("Trio")
		local ok, view = pcall(function()
			return http:JSONDecode(raw)
		end)
		last = if type(raw) == "string" and ok then view else nil
		card.sync(last, workspace:GetServerTimeNow())
	end
	player:GetAttributeChangedSignal("Trio"):Connect(read)
	read()
	task.spawn(function()
		while task.wait(1) do
			local now = workspace:GetServerTimeNow()
			if last and now >= last.nextAt + 2 then -- past UTC midnight (2 s of clock slack): a claim
				last = nil -- on a fresh day pays nothing and only re-syncs, so ask once for the new trio
				opts.onClaim()
			end
			local _ = o.card.Visible and card.sync(nil, now)
		end
	end)
	return card
end

return table.freeze(TrioCard)
