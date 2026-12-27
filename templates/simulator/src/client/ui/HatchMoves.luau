--!strict
-- HatchMoves (#1140): each hatch reveal beat on client/ui/HatchStage (HatchPlayer runs the
-- clock): the egg broods and rocks, alternate sides, each swing quicker and harder; the shell
-- tears off with the hatch sound (a camera punch on rare tiers); then the critter turning in
-- CritterView on a turning sunburst, or a multi-hatch as inventory cells, rarest first. Gated
-- motion holds still; tweens go through Motion, which snaps them.
local HatchMoves = {}

HatchMoves.SWAY = 14 -- degrees the egg rocks at the first swing; each later swing 15% more
HatchMoves.SPIN = 0.9 -- radians a second the camera orbits the critter
HatchMoves.TURN = 20 -- degrees a second the sunburst turns
HatchMoves.FLY = { top = { 0.3, -0.6, -30 }, bottom = { 0.6, 1.4, 20 } } -- x, y, degrees

-- True for the top two tiers above the commonest: the glow rings and the camera punch.
function HatchMoves.rare(rank: number, top: number): boolean
	return rank > 1 and rank >= top - 1
end

function HatchMoves.new(env: any)
	local stage, motion, UDim2 = env.stage, env.motion, env.rbx.UDim2
	local layout, E = env.rbx.Instance.new("UIGridLayout"), env.rbx.Enum -- the cells' grid
	layout.HorizontalAlignment, layout.VerticalAlignment =
		E.HorizontalAlignment.Center, E.VerticalAlignment.Center
	layout.SortOrder, layout.Parent = E.SortOrder.LayoutOrder, stage.grid
	local card: { any }, featured: any, swings: { number }, cells: { any } = {}, nil, {}, {}

	local m = {}
	-- The card (rarest first, up to GRID.max cells), its featured critter and its swings.
	function m.set(list: { any }, chosen: any, swingList: { number })
		card, featured, swings = list, chosen, swingList
		stage.egg.Rotation, stage.burst.Rotation = 0, 0
	end

	local function fly(half: any, to: { number })
		local goal = UDim2.fromScale(to[1], to[2]) -- device-check: ignore (the shell flies off)
		motion.tween(half, "tear", { Position = goal, Rotation = to[3] })
	end
	m.beat = {
		enter = function()
			motion.scale(stage.stage, "burst")
		end,
		anticipate = function()
			motion.scale(stage.egg, "pulse")
		end,
		tear = function()
			stage.egg.Rotation = 0
			env.sfx("hatch")
			fly(stage.top, HatchMoves.FLY.top)
			fly(stage.bottom, HatchMoves.FLY.bottom)
			if HatchMoves.rare(featured.rank, featured.top) then
				env.punch()
			end
		end,
		reveal = function()
			stage.egg.Visible = false
			if #card > 1 then
				local cols, rows = env.rules.grid(#card, env.portrait())
				layout.CellSize = UDim2.fromScale(0.94 / cols, 0.94 / rows)
				for i, c in card do
					cells[i] = env.cell({ name = c.name, tag = { hex = c.hex, word = c.word } })
					cells[i].LayoutOrder, cells[i].Parent = i, stage.grid
				end
				stage.grid.Visible = true
			else
				stage.art.Visible = true
				stage.glyph.Visible = not env.view.show(stage.art, featured.id)
				stage.initial(featured.name, featured.hex)
				motion.scale(stage.art, "burst")
			end
			stage.skip.Text = env.text.ok
		end,
	}

	-- One frame of `phase`, `t` seconds into its beat: the rocking, or the turning critter.
	function m.frame(phase: string, t: number, elapsed: number, dt: number)
		if not motion.enabled() then
			return
		elseif phase == "wobble" then
			for i, s in swings do
				if t < s or i == #swings then
					local side = if i % 2 == 1 then 1 else -1
					local lean = HatchMoves.SWAY * (1 + i * 0.15)
					stage.egg.Rotation = side * lean * math.sin(math.pi * math.min(1, t / s))
					return
				end
				t -= s
			end
		elseif phase == "reveal" or phase == "hold" then
			stage.burst.Rotation = (stage.burst.Rotation + HatchMoves.TURN * dt) % 360
			env.view.turn(elapsed * HatchMoves.SPIN)
		end
	end

	-- After the card closes: the viewport back to the pool, the cells gone (a card holds 9).
	function m.clear()
		env.view.drop()
		for _, cell in cells do
			cell:Destroy()
		end
		table.clear(cells)
	end
	return table.freeze(m)
end

return table.freeze(HatchMoves)
