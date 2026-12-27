--!strict
-- One pinned quest note on the hub notice board (#1180): a cream slip on a soft shadow, a sky
-- pin, a drawn reward glyph and amount, the goal, a spring bar and a green Claim; claimed, it
-- fades under a red ink stamp. set() shows what the server synced; onClaim only asks.
-- deps: rbx, theme (shared/Theme), motion, text (Rules.QUEST_TEXT), phone, activated.
local PaperKit = require("./PaperKit")
local QuestNote = {}
-- The bar runs through the middle of Claim's height: both centre on this line (Persia, 12-27).
QuestNote.MID = 0.55
QuestNote.HEIGHT = { phone = 84, wide = 96 } -- px at UIScale 1; the bar and Claim fit at 84
QuestNote.STAMP_TILT = -12 -- degrees: a hand-pressed stamp, the note itself hangs straight

function QuestNote.new(deps: any, o: { onClaim: (any) -> () })
	local r, T, motion, words = deps.rbx, deps.theme, deps.motion, deps.text
	local K, k, UDim2 = T.base, PaperKit.new(deps), r.UDim2
	local h = if deps.phone then QuestNote.HEIGHT.phone else QuestNote.HEIGHT.wide
	local left = math.floor(h * 0.62) + 26 -- the goal column starts past the glyph
	local frame = k.box(nil)
	frame.Name, frame.Size = "QuestNote", UDim2.new(1, 0, 0, h)
	local shadow = k.box(frame, K.ink, T.radius.small)
	shadow.Size, shadow.BackgroundTransparency = UDim2.fromScale(1, 1), 0.75
	k.at(shadow, 0, 0, 0, 3, 0, 5)
	local paper = k.box(frame, K.paper, T.radius.small, T.stroke.regular)
	paper.Size = UDim2.fromScale(1, 1)
	local grain = r.Instance.new("UIGradient")
	grain.Rotation, grain.Color =
		90, r.ColorSequence.new(k.hex(K.chalk), k.hex(T.mix(K.chalk, K.kraft, 0.3)))
	grain.Parent = paper
	local pin = k.box(paper, K.skyDeep, -1, T.stroke.regular)
	k.square(pin, 0.2, 0.5, 0)
	k.square(k.box(pin, K.chalk, -1), 0.34, 0.36, 0.34) -- the pin head's shine
	local holder = k.box(paper)
	holder.Name = "Holder"
	k.square(holder, 0.62, 0, 0.5)
	k.at(holder, 0.5, 0.5, 0, 14 + h * 0.31, 0.5, 0)
	local glyphs = k.glyphs(holder)
	local badge = k.label(holder, "number", K.chalk)
	badge.AutomaticSize, badge.ZIndex = r.Enum.AutomaticSize.XY, 4
	k.at(badge, 1, 1, 1, 10, 1, 8) -- the amount breaks the glyph's corner
	k.outline(badge, T.stroke.bold)
	local goal = k.label(paper, "label", K.ink)
	goal.Size = UDim2.new(0.74, -left, 0.32, 0) -- two lines end above the bar
	k.at(goal, 0, 0, 0, left, 0.08, 0)
	goal.TextXAlignment, goal.TextWrapped, goal.TextTruncate =
		r.Enum.TextXAlignment.Left, true, r.Enum.TextTruncate.AtEnd
	local track = k.box(paper, T.mix(K.kraft, K.paper, 0.45), -1, T.stroke.regular)
	track.ClipsDescendants = true -- the fill stays inside the rounded track
	k.at(track, 0, 0.5, 0, left, QuestNote.MID, 0)
	local fill = k.box(track, K.accent, -1)
	local count = k.label(track, "label", K.chalk)
	count.Size, count.ZIndex = UDim2.fromScale(1, 1), 3
	k.outline(count)
	local bar = motion.spring(0, function(x: number)
		fill.Size = UDim2.fromScale(math.clamp(x, 0, 1), 1)
	end)
	local claim = k.label(paper, "heading", K.chalk, "TextButton")
	claim.Size = UDim2.new(0.24, 0, 0.56, 0)
	k.at(claim, 1, 0.5, 1, -12, QuestNote.MID, 0)
	claim.BackgroundTransparency, claim.AutoButtonColor = 0, false
	k.corner(claim, T.radius.small)
	-- The ink edge rings the button, and the word is white SemiBold with a thin edge: a
	-- Contextual stroke on the heading face drew a thick black blob (Persia, 12-27).
	local edge = r.Instance.new("UIStroke")
	edge.ApplyStrokeMode = r.Enum.ApplyStrokeMode.Border
	edge.Thickness, edge.Color, edge.Parent = T.stroke.regular, k.hex(K.ink), claim
	claim.FontFace = r.Font.new(T.font("label", r.Font, r.Enum).Family, r.Enum.FontWeight.SemiBold)
	k.outline(claim, 1.5)
	local floor, Vector2 = r.Instance.new("UISizeConstraint"), r.Vector2
	floor.MinSize = Vector2.new(88, 44) -- a full touch target on any phone
	floor.Parent = claim
	motion.press(claim)
	local stamp = k.box(paper, nil, T.radius.small, T.stroke.bold)
	k.square(stamp, 0.62, 0.8, 0.5)
	stamp.Size, stamp.Rotation, stamp.ZIndex = UDim2.fromScale(1.5, 0.62), QuestNote.STAMP_TILT, 5
	local ring = stamp:FindFirstChildOfClass("UIStroke")
	ring.Color = k.hex(K.close)
	local ink = k.label(stamp, "heading", K.close)
	ink.Size, ink.Text, ink.ZIndex = UDim2.fromScale(1, 1), words.stamp, 5
	local shown: any = nil
	local note = { frame = frame, claim = claim }
	-- A Claim tap (mouse, touch or gamepad A via Activated) asks only while the note is ready.
	function note.tap()
		if shown and shown.state == "ready" then
			o.onClaim(shown)
		end
	end
	if deps.activated then -- (button, fn): Activated:Connect in game; Lune fakes have no signals
		deps.activated(claim, note.tap)
	end
	function note.set(n: any, line: string, reward: string)
		shown = n
		for icon, disc in glyphs do
			disc.Visible = icon == n.icon
		end
		badge.Text, goal.Text, count.Text = reward, line, `{n.got}/{n.goal}`
		local done = n.state ~= "open"
		-- A done note's bar stops 10 px short of Claim (0.24 wide, 12 from the edge).
		local span, inset = if done then 0.76 else 1, if done then -left - 22 else -left - 16
		track.Size = UDim2.new(span, inset, 0.26, 0) -- open notes run the bar to the edge
		fill.BackgroundColor3 = k.hex(if done then K.buy else K.accent)
		bar.set(n.fraction)
		claim.Visible = n.state == "ready" or n.state == "pending"
		claim.Active = n.state == "ready"
		claim.Text = if n.state == "pending" then words.wait else words.claim
		claim.BackgroundColor3 =
			k.hex(if n.state == "pending" then T.mix(K.buy, K.kraft, 0.55) else K.buy)
		stamp.Visible = n.state == "claimed"
		paper.BackgroundColor3 =
			k.hex(if n.state == "claimed" then T.mix(K.paper, K.kraft, 0.35) else K.paper)
		goal.TextTransparency = if n.state == "claimed" then 0.35 else 0
	end
	-- The server confirmed this claim: the stamp slams down and the slip gives under it.
	function note.stamp()
		stamp.Visible, ink.TextTransparency, ring.Transparency = true, 1, 1
		motion.scale(stamp, "pulse")
		motion.tween(ink, "fade", { TextTransparency = 0 })
		motion.tween(ring, "fade", { Transparency = 0 })
		motion.scale(paper, "open") -- the slip settles back under the blow
	end
	-- A gentle nudge for a ready Claim; optional juice, skipped under reduced motion or Lite.
	function note.bump()
		if claim.Visible and claim.Active and motion.enabled() then
			motion.scale(claim, "pulse")
		end
	end
	return note
end

return table.freeze(QuestNote)
