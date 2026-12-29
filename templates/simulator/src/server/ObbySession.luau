--!strict
-- Sky Obby sessions (#1800): the climb has no join intent — a player counts as in it while
-- their character stands inside a zone's SkyObby course, from Step1 through the chest. That
-- keeps the plaza HUD hidden for the climb (the session attribute is the rule every game
-- shares, #1893) and lets it come back the moment they hop off, finish or fall.
-- The bounds test is pure so specs run under Lune; the live side polls each player's root.
local ObbySession = {}

ObbySession.LIP = 14 -- studs past a course's bounding box that still count as on it
ObbySession.RISE = 24 -- studs under the box's lowest step or over its chest that still count

export type Box = { centre: Vector3, size: Vector3 }

-- Inside a course: its model's bounding box, footprint plus a lip, height plus the rise —
-- the same read Defence.onIsland makes of its arena so both sides of the HUD gate agree.
function ObbySession.onCourse(centre: Vector3, size: Vector3, at: Vector3): boolean
	local dx, dy, dz = at.X - centre.X, at.Y - centre.Y, at.Z - centre.Z
	local r = math.max(size.X, size.Z) / 2 + ObbySession.LIP
	return dx * dx + dz * dz <= r * r and math.abs(dy) <= size.Y / 2 + ObbySession.RISE
end

-- One player's mark against every course's box: enter "obby" while on one, clear only our
-- own mark off it (a dive's landing or a raid's rejoin is another game's attr to keep).
function ObbySession.mark(session: any, courses: { Box }, player: any, at: Vector3?)
	local on = false
	if at then
		for _, course in courses do
			if ObbySession.onCourse(course.centre, course.size, at) then
				on = true
				break
			end
		end
	end
	local active = session.active(player)
	if on and not active then
		session.enter(player, "obby")
	elseif active == "obby" and not on then
		session.leave(player, "obby")
	end
end

return table.freeze(ObbySession)
