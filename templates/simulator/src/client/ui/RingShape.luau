--!strict
-- RingShape (#1756): the pure layout maths for a part-built torus. A ring is SEG cylinder
-- parts stood on a circle, each rolled to its tangent and spanning a little more than its
-- chord so neighbours overlap and the seams never show at race distance. The tube is a
-- real hoop's ratio — a fat enough cylinder to read at speed, not the old SEG boxes.
--
-- client/RingBodies builds and pools the parts; this only does the numbers so the layout
-- specs need no engine:
--
--   local x, y, roll = RingShape.seat(r, RingShape.SEG, j)  -- where segment j sits
--   part.Size = Vector3.new(RingShape.span(r, seg), RingShape.tube(r), RingShape.tube(r))

local RingShape = {}

RingShape.SEG = 36 -- cylinder segments a drawn ring is made of
RingShape.SEG_LITE = 20 -- the Lite ring: 20 rings x 20 = 400 parts under Lite
RingShape.TUBE = 0.1 -- tube diameter : ring radius — a real hoop's ~1:9, reads at speed
RingShape.OVERLAP = 1.3 -- each segment spans this many chords, so seams never show

-- Which segment count a ring draws at: Lite gets the small ring, else the smooth one.
function RingShape.seg(lite: boolean): number
	return if lite then RingShape.SEG_LITE else RingShape.SEG
end

-- The arc one segment's centre covers, and its length once OVERLAP is added.
function RingShape.chord(r: number, seg: number): number
	return 2 * r * math.sin(math.pi / seg)
end
function RingShape.span(r: number, seg: number): number
	return RingShape.chord(r, seg) * RingShape.OVERLAP
end

-- The round cross-section: a Cylinder part's Y/Z (its diameter; the axis is its X).
function RingShape.tube(r: number): number
	return r * RingShape.TUBE
end

-- Where segment `j` (1..seg) sits on the ring's local XY circle, and the roll angle that
-- turns a Cylinder's X axis onto the tangent there: the tangent at angle a is
-- (-sin a, cos a), and a Z-roll of `a + pi/2` turns +X onto it.
function RingShape.seat(r: number, seg: number, j: number): (number, number, number)
	local a = (j - 1) * (2 * math.pi / seg)
	return math.cos(a) * r, math.sin(a) * r, a + math.pi / 2
end

-- The box a one-part torus mesh scales to (#1756's `mesh` hook): a unit torus authored in
-- the XY plane, hole along Z, grows to outer diameter `2r + tube`.
function RingShape.meshSize(r: number): (number, number, number)
	local d = 2 * r + RingShape.tube(r)
	return d, d, RingShape.tube(r)
end

return RingShape
