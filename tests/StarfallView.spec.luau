-- Starfall Catch's client view (#1756 S4, #1807) under a fake clock, rbx and part factory:
-- drops appear at their `at` and fall the right height per second, pools cap at LIVE, a
-- claim fires once in reach (wider on touch), the ring telegraphs the last second, and a
-- nil or result render parks everything. The mirrored constants must match the server's.
local Starfall = require("../templates/simulator/src/shared/Starfall")
local StarfallRound = require("../templates/simulator/src/server/StarfallRound")
local StarfallView = require("../templates/simulator/src/client/StarfallView")
local StarfallDrops = require("../templates/simulator/src/client/StarfallDrops")

-- A tiny rbx: CFrames compose translations (enough to read a body's height back), and
-- Instances record props and children.
local function fakeRbx()
	local cf = {}
	cf.__index = cf
	local function at(p: { number })
		return setmetatable({ p = p, Position = { p[1], p[2], p[3] } }, cf)
	end
	cf.__mul = function(a: any, b: any)
		return at({ a.p[1] + b.p[1], a.p[2] + b.p[2], a.p[3] + b.p[3] })
	end
	local rbx = {}
	rbx.Instance = {}
	function rbx.Instance.new(class: string)
		local o = { ClassName = class, children = {} }
		setmetatable(o, {
			__newindex = function(self, key, value)
				rawset(self, key, value)
				if key == "Parent" and type(value) == "table" and value.children then
					table.insert(value.children, self)
				end
			end,
		})
		return o
	end
	rbx.Vector3 = {
		new = function(x, y, z)
			return { x, y, z }
		end,
	}
	rbx.CFrame = {
		new = function(x, y, z)
			return at({ x or 0, y or 0, z or 0 })
		end,
		Angles = function()
			return at({ 0, 0, 0 })
		end,
	}
	rbx.Color3 = {
		fromHex = function(h)
			return h
		end,
	}
	rbx.Enum = { PartType = { Ball = 1, Cylinder = 2, Block = 3 } }
	return rbx
end

local function fakeDrops(made: { any })
	return {
		build = function(kind: string, rbx: any)
			local body = StarfallDrops.build(kind, rbx)
			table.insert(made, body)
			return body
		end,
	}
end

local function rig(opts: { touch: boolean?, root: { number }?, drops: { any } })
	local rbx, moves, made, claimed, clock = fakeRbx(), {}, {}, {}, { t = 0 }
	local S = {
		round = function()
			return opts.drops
		end,
		FALL = Starfall.FALL,
		MAGNET = Starfall.MAGNET,
		guided = function()
			return opts.drops
		end,
	}
	local view = StarfallView.mount({
		rbx = rbx,
		S = S,
		drops = fakeDrops(made),
		parent = { children = {} },
		bowl = function()
			return rbx.CFrame.new(100, 0, 100)
		end,
		now = function()
			return clock.t
		end,
		where = function()
			return opts.root
		end,
		touch = opts.touch or false,
		claim = function(i)
			table.insert(claimed, i)
		end,
		bulkMove = function(parts, cframes)
			for k, p in parts do
				moves[p] = cframes[k].p
			end
		end,
	})
	return { view = view, moves = moves, made = made, claimed = claimed, clock = clock }
end

return function(t)
	t.test("the mirrored constants match server/StarfallRound", function()
		t.expect(StarfallView.ID == StarfallRound.ID, "minigame id")
		t.expect(StarfallView.HIGH == StarfallRound.HIGH, "fall height")
		t.expect(StarfallView.REACH == StarfallRound.REACH, "catch reach")
		t.expect(StarfallDrops.REACH == StarfallRound.REACH, "ring radius")
	end)

	t.test("a drop appears at its `at` and falls HIGH over FALL seconds", function()
		local r = rig({ drops = { { kind = "star", x = 5, z = 5, at = 1 } } })
		r.view.render({ id = "catch", phase = "intro", seed = 9, left = 3 })
		r.clock.t = 3.9 -- t0 = 3: still 0.1 s early
		r.view.step()
		t.expect(r.view.live() == 0, "not drawn before its time")
		r.clock.t = 4 -- age 0: at the top of the fall
		r.view.step()
		t.expect(r.view.live() == 1, "drawn once due")
		local lead = r.moves[r.made[1].parts[1].part]
		t.expect(lead and lead[2] == StarfallView.HIGH, "starts at HIGH")
		r.clock.t = 5.5 -- age 1.5 of 3 s: half way down
		r.view.step()
		t.expect(
			math.abs(r.moves[r.made[1].parts[1].part][2] - StarfallView.HIGH / 2) < 0.01,
			"half way at half time"
		)
		r.clock.t = 7.4 -- past FALL + grace: landed, parked for good
		r.view.step()
		t.expect(r.view.live() == 0, "parked after landing")
	end)

	t.test("a landing shadow tracks the fall; the ring shows for the last second", function()
		local r = rig({ drops = { { kind = "star", x = 0, z = 0, at = 1 } } })
		r.view.render({ id = "catch", phase = "play", seed = 9 }) -- play sync fires at t0
		r.clock.t = 2.4 -- age 1.4: falling, before the ring's last second
		r.view.step()
		t.expect(r.made[1].ring.Transparency == 1, "ring hidden before the last second")
		t.expect(r.made[1].shadow.Transparency == 0.78, "soft shadow telegraphs the landing")
		t.expect(r.moves[r.made[1].shadow][2] < 1, "shadow sits on the floor")
		r.clock.t = 3 -- age 2 of 3: inside the last second
		r.view.step()
		t.expect(r.made[1].ring.Transparency == 0.7, "ring marks the landing")
		t.expect(r.made[1].shadow.Transparency == 0.45, "the shadow deepens at landing")
		t.expect(r.moves[r.made[1].ring][2] < 1, "ring sits on the floor")
	end)

	t.test("the tutor's next target moves to the next unclaimed landing", function()
		local drops = {
			{ kind = "star", x = 4, z = 0, at = 1 },
			{ kind = "star", x = 8, z = 0, at = 2 },
		}
		local r = rig({ drops = drops, root = { 4, 1.3, 0 } })
		r.view.render({ id = "catch", phase = "play", seed = 1, guided = true })
		local first = r.view.nextTarget()
		t.expect(first[1] == 104 and first[3] == 100, "the first landing in world space")
		r.clock.t = 3.9 -- the first star is at the root; the second is still falling
		r.view.step()
		local second = r.view.nextTarget()
		t.expect(#r.claimed == 1 and second[1] == 108, "the next landing after the catch")
	end)
	t.test("the pool never exceeds LIVE drops", function()
		local many = {}
		for i = 1, StarfallView.LIVE + 16 do
			table.insert(many, { kind = "star", x = i, z = i, at = 0 })
		end
		local r = rig({ drops = many })
		r.view.render({ id = "catch", phase = "play", seed = 1 })
		r.view.step()
		t.expect(r.view.live() == StarfallView.LIVE, "LIVE live, the rest just aren't drawn")
	end)

	t.test("LIVE covers a real round's busiest moment, so every drop is drawn", function()
		for _, seed in { 1, 7, 42, 99, 1234, 31337 } do
			local drops, peak = Starfall.round(seed), 0
			for now = 0, Starfall.ROUND, 0.05 do
				local n = 0
				for _, d in drops do
					n += if now >= d.at and now - d.at <= Starfall.FALL + 0.3 then 1 else 0
				end
				peak = math.max(peak, n)
			end
			t.expect(peak <= StarfallView.LIVE, `seed {seed}: {peak} falling at once`)
		end
	end)

	t.test("claim fires once, in reach only, with the touch magnet's wider reach", function()
		local drop = { { kind = "star", x = 0, z = 0, at = 0 } }
		local out = rig({ drops = drop, root = { 5, 2, 0 } }) -- 5 studs off: past REACH
		out.view.render({ id = "catch", phase = "play", seed = 1 })
		out.clock.t = 1
		out.view.step()
		t.expect(#out.claimed == 0, "no claim out of reach")
		local inR = rig({ drops = drop, root = { 2, 2, 0 } }) -- inside REACH, at fall height
		inR.view.render({ id = "catch", phase = "play", seed = 1 })
		inR.clock.t = 1.5 -- age 0.5: y = 47, still far over the root's head
		inR.view.step()
		t.expect(#inR.claimed == 0, "a star still overhead isn't caught")
		inR.clock.t = 2.9 -- y = 1.3: at the root's height
		inR.view.step()
		inR.view.step()
		t.expect(#inR.claimed == 1 and inR.claimed[1] == 1, "claimed exactly once")
		local touch = rig({ drops = drop, root = { 5.5, 0.1, 0 }, touch = true }) -- 5.5 < 4+2
		touch.view.render({ id = "catch", phase = "play", seed = 1 })
		touch.clock.t = 2.9
		touch.view.step()
		t.expect(#touch.claimed == 1, "the touch magnet catches what a mouse can't")
	end)

	t.test("render(nil) or a result sync parks every drop", function()
		local r = rig({
			drops = {
				{ kind = "star", x = 0, z = 0, at = 0 },
				{ kind = "gold", x = 3, z = 0, at = 0 },
			},
		})
		r.view.render({ id = "catch", phase = "play", seed = 1 })
		r.view.step()
		t.expect(r.view.live() == 2, "both drawn")
		r.view.render({ id = "catch", phase = "result" })
		t.expect(r.view.live() == 0, "result parks the round")
		local again = rig({ drops = { { kind = "star", x = 0, z = 0, at = 0 } } })
		again.view.render({ id = "catch", phase = "play", seed = 1 })
		again.view.step()
		again.view.render(nil)
		t.expect(again.view.live() == 0, "nil parks it too")
		t.expect(r.made[1].ring.Transparency == 1, "rings hide with their drops")
		t.expect(r.made[1].shadow.Transparency == 1, "shadows hide with their drops")
	end)
	t.test("a body clones its Blender mesh with a glow, its ring in the kind's tone", function()
		local rbx, asked = fakeRbx(), {}
		local meshes = {
			FindFirstChild = function(_, name: string)
				table.insert(asked, name)
				return {
					FindFirstChildWhichIsA = function()
						return {
							Clone = function()
								return rbx.Instance.new("MeshPart")
							end,
						}
					end,
				}
			end,
		}
		local tokens = { paper = "#ffffff", premium = "#ffc94d", close = "#fa5252" }
		for kind, mesh in StarfallDrops.MESH do
			local body = StarfallDrops.build(kind, rbx, meshes, tokens)
			t.expect(
				#body.parts == 2 and asked[#asked] == mesh,
				`{kind}: mesh plus a visible core, from {mesh}`
			)
			t.expect(body.parts[2].part.Name == "VisibleCore", `{kind}: the fallback core draws`)
			t.expect(body.shadow.Transparency == 1, `{kind}: its landing shadow starts hidden`)
			t.expect(
				body.ring.Color == rbx.Color3.fromHex(tokens[StarfallDrops.TONE[kind]]),
				`{kind} ring tone`
			)
		end
		t.expect(
			#StarfallDrops.build("star", rbx).parts == #StarfallDrops.LOOK.star,
			"no folder: the part look"
		)
	end)
end
