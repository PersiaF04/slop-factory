--!strict
-- The hub quest notice board (#1180): paper tabs, a refresh timer with a drawn clock, and a
-- kraft board of pinned QuestNotes pooled by slot. A tapped Claim waits as pending (reopening
-- after PENDING s); the stamp plays only once the server's sync shows the claim.
-- Phone-first (#1756): notes pin under "Ready to claim" / "In progress" / "Done" headers
-- (shared/QuestBoard.sections keeps slate order inside each), and the ready header's
-- Claim all asks once per claimable note through the same per-note claim callback.
-- o: parent, order, tabs, onTab, claim, claimed, goal, badge, timer; show(tab, rows, counts).
local PaperKit = require("./PaperKit")
local QuestNote = require("./QuestNote")
local QuestBoard = {}

function QuestBoard.new(deps: any, o: any)
	local r, T, k, Notes = deps.rbx, deps.theme, PaperKit.new(deps), deps.notes -- shared/QuestBoard
	local K, UDim2 = k.tokens, r.UDim2
	local root = k.box(o.parent)
	root.Name, root.LayoutOrder, root.AutomaticSize = "QuestBoard", o.order, r.Enum.AutomaticSize.Y
	root.Size = UDim2.new(1, 0, 0, 0)
	local function stack(gui: any, across: boolean, gap: number)
		local l = r.Instance.new("UIListLayout")
		l.FillDirection = r.Enum.FillDirection[if across then "Horizontal" else "Vertical"]
		l.SortOrder, l.Padding = r.Enum.SortOrder.LayoutOrder, r.UDim.new(0, gap)
		l.VerticalAlignment, l.Parent = r.Enum.VerticalAlignment.Center, gui
	end
	stack(root, false, 10)
	local row = k.box(root)
	row.Size, row.LayoutOrder = UDim2.new(1, 0, 0, 48), 1
	stack(row, true, 6)
	row:FindFirstChildOfClass("UIListLayout").HorizontalFlex = r.Enum.UIFlexAlignment.Fill
	local tabs, current, shown: { any } = {}, o.tabs[1].id, {}
	local pending, last, lastTab, lastRows, lastCounts = {}, {}, nil, {}, {}
	local show: (string, any, any) -> ()
	for i, tab in o.tabs do
		local b = k.label(row, "label", K.ink, "TextButton")
		b.Size = UDim2.new(0.3, 0, 0, 48) -- 48 pt tall; the row's Fill flex shares the width
		b.Text, b.LayoutOrder, b.BackgroundTransparency, b.AutoButtonColor = tab.label, i, 0, false
		k.corner(b, T.radius.small)
		local edge = r.Instance.new("UIStroke") -- the paper tab's ink edge, not its text
		edge.ApplyStrokeMode, edge.Thickness = r.Enum.ApplyStrokeMode.Border, T.stroke.regular
		edge.Color, edge.Parent = k.hex(K.ink), b
		deps.motion.press(b)
		local dot = k.label(b, "label", K.chalk)
		dot.BackgroundTransparency, dot.BackgroundColor3, dot.ZIndex = 0, k.hex(K.close), 3
		k.square(dot, 0.5, 1, 0)
		k.corner(dot, -1)
		k.outline(dot)
		tabs[tab.id] = { button = b, dot = dot }
		if deps.activated then
			deps.activated(b, function()
				current = tab.id
				o.onTab(tab.id)
			end)
		end
	end
	local strip = k.box(root)
	strip.Size, strip.LayoutOrder = UDim2.new(1, 0, 0, 30), 2
	stack(strip, true, 8)
	local face = k.box(strip, K.paper, -1, T.stroke.regular)
	k.square(face, 0.8, 0, 0)
	for i, hand in { { 0.34, 0 }, { 0.24, 120 } } do -- the clock's minute and hour hands
		local h = k.box(face, K.ink)
		h.Size, h.Rotation, h.ZIndex = UDim2.fromScale(0.1, hand[1]), hand[2], 1 + i
		k.at(h, 0.5, 1, 0.5, 0, 0.5, 0)
	end
	local timer = k.label(strip, "body", K.chalk)
	timer.Size, timer.TextXAlignment = UDim2.new(1, -40, 1, 0), r.Enum.TextXAlignment.Left
	k.outline(timer)
	local cork = k.box(root, K.kraft, T.radius.large, T.stroke.regular)
	cork.Size = UDim2.new(1, 0, 0, 0)
	cork.LayoutOrder, cork.AutomaticSize = 3, r.Enum.AutomaticSize.Y
	local pad = r.Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = r.UDim.new(0, 18), r.UDim.new(0, 14)
	pad.PaddingLeft, pad.PaddingRight, pad.Parent = r.UDim.new(0, 12), r.UDim.new(0, 12), cork
	stack(cork, false, 18)
	-- Section headers on the cork (#1756); the ready one is a 44 pt row carrying Claim all.
	local words, heads = deps.text, {}
	local LABEL = { ready = words.secReady, active = words.secActive, done = words.claimed }
	for _, id in Notes.SECTIONS do
		local h = k.box(cork)
		h.Name, h.Visible = "QuestSection", false
		h.Size = UDim2.new(1, 0, 0, if id == "ready" then 44 else 30)
		local l = k.label(h, "label", T.textOn(K, "kraft"))
		l.Size, l.TextXAlignment = UDim2.new(0.6, 0, 1, 0), r.Enum.TextXAlignment.Left
		k.at(l, 0, 0.5, 0, 0, 0.5, 0)
		heads[id] = { row = h, label = l, text = LABEL[id] }
	end
	local all = k.label(heads.ready.row, "label", K.chalk, "TextButton")
	all.Name = "ClaimAll"
	all.Text = words.claimAll
	all.Size = UDim2.new(0.36, 0, 1, 0) -- the 44 pt header row is the touch target's height
	k.at(all, 1, 0.5, 1, 0, 0.5, 0)
	all.BackgroundTransparency, all.AutoButtonColor, all.BackgroundColor3 = 0, false, k.hex(K.buy)
	k.corner(all, T.radius.small)
	local allEdge = r.Instance.new("UIStroke") -- the same ink edge the paper tabs wear
	allEdge.ApplyStrokeMode, allEdge.Thickness, allEdge.Color, allEdge.Parent =
		r.Enum.ApplyStrokeMode.Border, T.stroke.regular, k.hex(K.ink), all
	local floor = r.Instance.new("UISizeConstraint")
	floor.MinSize, floor.Parent = r.Vector2.new(88, 44), all -- a full touch target
	deps.motion.press(all)
	local pool: { any } = {}
	local function ask(n: any)
		pending[n.id] = true
		o.claim(n)
		show(current, lastRows, lastCounts)
		deps.delay(Notes.PENDING, function() -- no confirmation: the Claim reopens
			if pending[n.id] then
				pending[n.id] = nil
				show(current, lastRows, lastCounts)
			end
		end)
	end
	if deps.activated then
		-- Claim all (#1756): one claim call per claimable note on the open tab; each goes
		-- through ask() so it waits as pending and reopens if the server stays silent.
		deps.activated(all, function()
			for _, n in shown do
				if n.state == "ready" then
					ask(n)
				end
			end
		end)
	end
	show = function(tab: string, rows: any, counts: any)
		current, lastRows, lastCounts = tab, rows, counts or {}
		local notes = Notes.notes(rows, pending)
		local stamps = if lastTab == tab then Notes.stamped(last, notes) else {}
		local order, seen = 0, {}
		shown = {}
		for _, sec in Notes.sections(notes) do -- headers split ready / active / done
			order += 1
			local h = heads[sec.id]
			h.row.LayoutOrder, h.row.Visible = order, true
			h.label.Text = `{h.text} ({#sec.notes})`
			seen[sec.id] = true
			for _, n in sec.notes do
				order += 1
				local i = #shown + 1
				shown[i] = n
				pool[i] = pool[i] or QuestNote.new(deps, { onClaim = ask })
				pool[i].frame.LayoutOrder, pool[i].frame.Parent = order, cork
				pool[i].frame.Visible = true
				pool[i].set(n, o.goal(n), o.badge(n))
				if table.find(stamps, n.id) then
					pending[n.id] = nil
					pool[i].stamp()
					o.claimed(pool[i].frame, n)
				end
			end
		end
		for i = #shown + 1, #pool do
			pool[i].frame.Visible = false
		end
		for id, h in heads do -- a slate with no claimed picks hides the Done header
			h.row.Visible = seen[id] == true
		end
		last, lastTab = notes, tab
		for id, t in tabs do
			local on = id == tab
			t.button.BackgroundColor3 = k.hex(if on then K.paper else K.kraft)
			t.button.TextColor3 = k.hex(if on then K.ink else T.textOn(K, "kraft"))
			t.dot.Text, t.dot.Visible = `{lastCounts[id] or 0}`, (lastCounts[id] or 0) > 0
		end
		timer.Text = o.timer(tab)
	end
	local board, beat = { root = root }, 0
	board.show = show
	function board.hideTab(id: string, hidden: boolean)
		if tabs[id] then
			tabs[id].button.Visible = not hidden
		end
	end
	-- Claimable now on `rows` (the present button's badge), knowing which taps still wait.
	function board.count(rows: any): number
		return Notes.claimable(Notes.notes(rows, pending))
	end
	function board.tick()
		beat += 1
		timer.Text = o.timer(current)
		for i, n in shown do
			if beat % 2 == 0 and n.state == "ready" then
				pool[i].bump() -- every other second, a ready Claim nudges
			end
		end
	end
	return board
end

return table.freeze(QuestBoard)
