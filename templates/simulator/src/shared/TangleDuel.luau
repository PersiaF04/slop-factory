--!strict
-- Tangle duels (#852 lane G): when two players' kites fly within `reach` studs, their strings
-- tangle and a short timing game starts. A marker swings across a bar and back every `period`
-- seconds; each player taps once while the duel is open (`window` seconds), and the tap nearest
-- the bar's centre wins `bonus` Trains of Breeze. Nobody loses anything, so it stays playful. A
-- player tangles again only after `cooldown` seconds. The server judges every tap by its clock.

local TangleDuel = {}

export type Spec = {
	reach: number, -- studs between two kites that tangles them
	period: number, -- seconds for the marker to swing across the bar and back
	window: number, -- seconds a duel takes taps; at least one swing
	cooldown: number, -- seconds before a player can tangle again; at least the window
	bonus: number, -- Breeze for the winner, in Trains at the winner's current gain
}
type TapMap = { [number]: number }
export type Duel = { a: number, b: number, start: number, taps: TapMap, guided: boolean? }

TangleDuel.GUIDED_BOT = 0.2 -- the practice rival's centre score: beatable, not free
function TangleDuel.guided(spec: Spec): Spec
	local easy = table.clone(spec)
	easy.period *= 2.5
	return easy
end
-- What is wrong with a `tangle:` block the schema can't see (empty when it is fine).
function TangleDuel.validate(spec: Spec): { string }
	local errors = {}
	if spec.window < spec.period then
		table.insert(errors, "window: must be at least period, so each player sees a full swing")
	end
	if spec.cooldown < spec.window then
		table.insert(errors, "cooldown: must be at least window, one duel at a time")
	end
	return errors
end

-- Whether players `a` and `b`, `distance` studs apart at `now`, tangle. `last` maps a player to
-- when their last duel started. Returns ok and why not.
function TangleDuel.tangles(
	spec: Spec,
	a: number,
	b: number,
	distance: number,
	now: number,
	last: { [number]: number }
): (boolean, string?)
	if a == b then
		return false, "can't tangle itself"
	elseif distance > spec.reach then
		return false, "too far apart"
	end
	for _, who in { a, b } do
		if last[who] and now - last[who] < spec.cooldown then
			return false, "still untangling"
		end
	end
	return true, nil
end

-- Starts a duel between `a` and `b` at `now` and marks both players' cooldowns in `last`.
function TangleDuel.start(a: number, b: number, now: number, last: { [number]: number }): Duel
	last[a], last[b] = now, now
	return { a = a, b = b, start = now, taps = {} }
end

-- The marker's spot on the bar `t` seconds into a duel: 0 at the left edge, 1 at the right,
-- swinging there and back once a period. The client draws it from the same maths.
function TangleDuel.marker(spec: { period: number }, t: number): number
	local phase = (t / spec.period) % 1
	return if phase < 0.5 then phase * 2 else 2 - phase * 2
end

-- A tap's score: 1 dead centre, 0 at either edge.
function TangleDuel.score(spec: Spec, t: number): number
	return 1 - 2 * math.abs(TangleDuel.marker(spec, t) - 0.5)
end

-- Judges `who`'s tap at the server's `now`: one tap per player, only inside the window.
function TangleDuel.tap(spec: Spec, duel: Duel, who: number, now: number): (boolean, string?)
	local t = now - duel.start
	if who ~= duel.a and who ~= duel.b then
		return false, "not in this duel"
	elseif t < 0 or t > spec.window then
		return false, "the duel is closed"
	elseif duel.taps[who] then
		return false, "already tapped"
	end
	duel.taps[who] = TangleDuel.score(spec, t)
	return true, nil
end

-- Whether the duel is over. Guided practice runs its window, so its last coach step shows.
function TangleDuel.over(spec: Spec, duel: Duel, now: number): boolean
	local both = duel.taps[duel.a] ~= nil and duel.taps[duel.b] ~= nil
	return (both and not duel.guided) or now - duel.start > spec.window
end

-- The winner and their Breeze (`bonus` Trains at `gain`): the higher score, or the only player
-- who tapped. A tie or no taps has no winner and pays nothing.
function TangleDuel.settle(spec: Spec, duel: Duel, gain: number): (number?, number)
	local a, b = duel.taps[duel.a] or -1, duel.taps[duel.b] or -1
	if a == b then
		return nil, 0
	end
	return if a > b then duel.a else duel.b, spec.bonus * gain
end

return TangleDuel
