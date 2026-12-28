--!strict
-- TangleBar (#1756 T3, #1827): the Tangle Duels timing bar on the mgTangle slot — a
-- full-width strip in the lower half, whose whole root is the tap zone. Zone/core come
-- from `ROUND[r]`; the marker sweeps `TangleMatch.marker` on the injected clock. My
-- judged tap pops a Perfect!/Hit/Miss chip where the marker stopped, the rival's tap is
-- a ghost tick, a stun freezes the marker with a crackle, two pips a side track wins.
-- The client sends tap intents only; the server judges. Art lives in TangleTrack.
--
--   bar.render({ round = 1, me = 0, rival = 0 })  -- a round's sync (nil hides the bar)

local TangleBar = {}

TangleBar.TEXT = table.freeze({
	win = "You win %d–%d",
	lose = "You lose %d–%d",
	delta = "%+d · %s",
	perfect = "Perfect!",
	hit = "Hit",
	miss = "Miss",
})

function TangleBar.mount(d: any)
	local rbx, Theme, S, text = d.rbx, d.theme, d.S, TangleBar.TEXT
	local Vector2 = rbx.Vector2
	local track = d.track(rbx, Theme, nil) -- TangleTrack.build; root set below
	local root = rbx.Instance.new("TextButton") -- the whole slot root is the tap zone
	local floor = rbx.Instance.new("UISizeConstraint")
	floor.MinSize, floor.Parent = Vector2.new(44, 44), root
	root.Name, root.Text, root.AutoButtonColor = "TangleBar", "", false
	root.BackgroundTransparency, root.Visible = 1, false
	d.Fit.apply(root, d.slot)
	root.Parent = d.layer
	track.track.Parent, track.result.Parent = root, root
	root.Activated:Connect(d.tap) -- a tap intent; the server judges it

	local api: any = { root = root }
	local round, t0, stunAt, pos, frozen = 0, 0, 0, 0, 0

	local function linger(node: any) -- a node shows briefly, then fades
		node.Visible = true
		d.delay(0.8, function() -- the chip or ghost tick lingers 0.8 s
			node.Visible = false
		end)
	end

	function api.render(state: any)
		if not state then
			root.Visible = false
			return
		end
		root.Visible = true
		if state.result then
			local r = state.result
			track.result.Text = string.format(if r.won then text.win else text.lose, r.me, r.rival)
				.. " · "
				.. string.format(text.delta, r.delta, S.tier(r.rating))
			track.result.Visible = true
		end
		if state.round and state.round ~= round then -- a new round re-arms the sweep
			round, t0 = state.round, d.now()
			local z = S.ROUND[math.min(round, 3)].zone -- zone shrinks each round
			track.zone.Size, track.core.Size =
				rbx.UDim2.fromScale(z, 1), rbx.UDim2.fromScale(z * S.CORE, 1) -- device-check: ignore (zone/core fill the slot-laid track)
		end
		for i = 1, 2 do
			track.pips[`Me{i}`].Visible = (state.me or 0) >= i
			track.pips[`Rival{i}`].Visible = (state.rival or 0) >= i
		end
		if state.stun then -- my marker freezes and crackles for STUN seconds
			stunAt, frozen = d.now() + S.STUN, pos
		end
	end

	function api.step()
		if not root.Visible then
			return
		end
		local clock = d.now()
		pos = if clock < stunAt
			then frozen + 0.012 * math.sin(clock * 80) -- the crackle
			else S.marker(round, clock - t0, d.seed)
		track.marker.Position = rbx.UDim2.fromScale((pos + 1) / 2, 0.5) -- device-check: ignore (the marker rides the bar)
	end

	local KIND_INK = { perfect = Theme.base.premium, hit = Theme.base.accent }
	function api.tap(tap: { kind: string, pos: number })
		track.pop.Text = text[tap.kind] or text.miss
		track.pop.TextColor3 = rbx.Color3.fromHex(KIND_INK[tap.kind] or Theme.base.ink)
		track.pop.Position = rbx.UDim2.fromScale((tap.pos + 1) / 2, -0.6) -- device-check: ignore (the chip floats over the bar)
		linger(track.pop)
	end

	function api.rival(p: number) -- the rival's tap: a faint ghost tick, briefly
		track.ghost.Position = rbx.UDim2.fromScale((p + 1) / 2, 0.5) -- device-check: ignore (the ghost rides the bar)
		linger(track.ghost)
	end

	return api
end

return TangleBar
