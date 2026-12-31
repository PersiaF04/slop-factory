--!strict
-- HatchPlayer (#1140): the hatch reveal's clock. After the SERVER has granted this player's
-- critters, it plays shared/HatchReveal's beats through HatchMoves on HatchStage, a card at a
-- time from a bounded queue. Skip (a tap, Enter, gamepad B) jumps to the reveal, then away;
-- each card reports once whether it was skipped. Auto Hatch and any overflow keep to the toast.
-- One PreRender hook and one skip binding, only while a card is up.
local HatchPlayer = {}

export type Card = { id: string, name: string, word: string, hex: string, rank: number, top: number }

function HatchPlayer.new(env: any)
	local rules, stage, motion, moves = env.rules, env.stage, env.motion, env.moves
	local queue, beats: any, elapsed, phase, index = rules.queue(), nil, 0, "", 0
	local skipped, closing, stop, unbind = false, false, nil :: any, nil :: any

	local nextCard, step
	local function finish()
		if closing then
			return
		end
		closing = true
		stop()
		unbind()
		env.report(skipped)
		motion.close(stage.stage, function()
			moves.clear()
			stage.root.Visible, closing = false, false
			nextCard()
		end)
	end
	-- Before the critter shows, straight to it; once it shows, away.
	local function onSkip()
		if not stage.root.Visible or closing then
			return
		elseif phase == "reveal" or phase == "hold" then
			return finish()
		end
		skipped, elapsed = true, rules.skip(beats, elapsed)
		step(0) -- the reveal at once, not next frame
	end
	env.on(stage.root, "Activated", onSkip)
	env.on(stage.skip, "Activated", onSkip)

	-- Every beat passed this frame runs once it is reached; a skip or a hitch that jumps past
	-- the reveal still runs it, so the critter always shows.
	function step(dt: number)
		elapsed += dt
		local now = index
		for k = #beats, index + 1, -1 do
			if elapsed >= beats[k].at then
				now = k
				break
			end
		end
		for k = index + 1, now do
			index, phase = k, beats[k].phase
			if phase == "dismiss" then
				return finish()
			end
			local fn = moves.beat[phase]
			if fn and (k == now or phase == "reveal") then
				fn()
			end
		end
		moves.frame(phase, elapsed - beats[index].at, elapsed, dt)
	end

	function nextCard()
		local card = queue.take()
		if #card == 0 then
			return
		end
		table.sort(card, function(a, b) -- rarest first: it gets the spin and the first cell
			return a.rank > b.rank
		end)
		local featured, fast = card[1], env.fast()
		local gated = not motion.enabled()
		local epic = featured.rank == featured.top and featured.top > 1
		beats = rules.timeline(
			env.presets,
			featured.rank,
			featured.top,
			{ fast = fast, gated = gated, epic = epic }
		)
		local swing = env.presets.rock.time * (if fast then rules.FAST else 1)
		moves.set(
			card,
			featured,
			rules.wobbles(swing, featured.rank, featured.top),
			if epic then beats[1].seconds else nil
		)
		stage.paint({
			hex = featured.hex,
			word = featured.word,
			name = if #card > 1 then "" else featured.name,
			rare = env.rare(featured.rank, featured.top),
		})
		stage.skip.Text = env.text.skip
		motion.scaleOf(stage.stage).Scale = 1 -- a gated card never runs the enter pop
		elapsed, phase, index, skipped, stage.root.Visible = 0, "", 0, false, true
		stop, unbind = env.onStep(step), env.bindSkip(onSkip)
		env.focus(stage.skip)
		step(0)
	end

	local api = {}
	-- Shows a batch of fresh critters (one inventory sync); `auto` while Auto Hatch runs.
	function api.push(batch: { Card }, auto: boolean)
		local spill = if rules.mode(#batch, auto) == "toast" then batch else queue.push(batch)
		for _, c in spill do
			env.toast(c)
		end
		if not stage.root.Visible then
			nextCard()
		end
	end
	return table.freeze(api)
end

return table.freeze(HatchPlayer)
