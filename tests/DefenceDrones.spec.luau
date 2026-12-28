-- Defence drones (#1611 redesign): every enemy type has a look, the pool draws sync state
-- and damaged drones borrow a pooled bar.
local Defence = require("../templates/simulator/src/shared/Defence")
local DefenceDrones = require("../templates/simulator/src/client/DefenceDrones")
local DefenceLayout = require("../templates/simulator/src/shared/DefenceLayout")
local CritterClips = require("../templates/simulator/src/shared/CritterClips")
local roblox = require("@lune/roblox")

-- A minimal rbx fake: Instance trees record children and fields; CFrame marks its pose so
-- BulkMoveTo calls can be counted.
local function fakeRbx()
	local made = {}
	local cf = {}
	cf.__mul = function(a: any, b: any)
		return { root = a, offset = b }
	end
	local rbx = {}
	rbx.Instance = {}
	function rbx.Instance.new(class: string)
		local o = { ClassName = class, children = {} }
		function o:GetChildren()
			return self.children
		end
		setmetatable(o, {
			__newindex = function(self, key, value)
				rawset(self, key, value)
				if key == "Parent" and type(value) == "table" and value.children then
					table.insert(value.children, self)
				end
			end,
		})
		table.insert(made, o)
		return o
	end
	rbx.Vector3 = {
		new = function(x, y, z)
			return { x, y, z }
		end,
	}
	rbx.CFrame = {
		new = function(...)
			return setmetatable({ "cf", ... }, cf)
		end,
		lookAt = function(eye, target)
			return setmetatable({ "look", eye, target }, cf)
		end,
		Angles = function(x, y, z)
			return setmetatable({ "angles", x, y, z }, cf)
		end,
	}
	rbx.UDim2 = {
		new = function(a, b, c, d)
			return { a, b, c, d }
		end,
	}
	rbx.Color3 = {
		fromHex = function(hex)
			return hex
		end,
	}
	rbx.Enum = { PartType = { Ball = 1, Cylinder = 2, Block = 3 }, BulkMoveMode = {} }
	return rbx, made
end

return function(t)
	t.test("every drone type has a distinct, cheap look and the walker is the giant", function()
		for typeId in Defence.ENEMIES do
			local look = DefenceDrones.LOOK[typeId]
			t.expect(look ~= nil, `{typeId} has a look`)
			t.expect(#look.parts >= 1 and #look.parts <= 6, `{typeId} is a few parts`)
			local colours = {}
			for _, part in look.parts do
				t.expect(part[3][1] > 0 and part[3][2] > 0 and part[3][3] > 0, "a real size")
				colours[part[5]] = true
			end
			t.expect(type(look.lift) == "number" and type(look.bar) == "number", "lift + bar")
		end
		local types = 0
		for _ in Defence.ENEMIES do
			types += 1
		end
		local looks = 0
		for _ in DefenceDrones.LOOK do
			looks += 1
		end
		t.expect(looks == types, "a look per type, none spare")
		t.expect(DefenceDrones.LOOK.walker.parts[1][3][1] >= 8, "the walker dwarfs the rest")
	end)

	t.test("diff reports arrivals and departures", function()
		local seen = {}
		local arrived, gone = DefenceDrones.diff({ enemies = { { id = 1 }, { id = 2 } } }, seen)
		t.expect(#arrived == 2 and #gone == 0, "two arrive")
		seen[1], seen[2] = true, true
		arrived, gone = DefenceDrones.diff({ enemies = { { id = 2 } } }, seen)
		t.expect(#arrived == 0 and gone[1] == 1, "one leaves")
	end)

	t.test("a render places each part once and bars only the hurt", function()
		local rbx, made = fakeRbx()
		local parent = rbx.Instance.new("Folder")
		local moved = {}
		local drones = DefenceDrones.mount({}, {
			rbx = rbx,
			parent = parent,
			layout = DefenceLayout,
			bulkMove = function(parts, cframes)
				moved[#moved + 1] = #parts
				t.expect(#parts == #cframes, "one cframe per part")
			end,
		})
		drones.render({
			enemies = {
				{ id = 1, typeId = "scout", d = 10, hp = 40, maxHp = 40 },
				{ id = 2, typeId = "plated", d = 30, hp = 10, maxHp = 60 },
			},
		})
		local scout = #DefenceDrones.LOOK.scout.parts
		local plated = #DefenceDrones.LOOK.plated.parts
		t.expect(moved[1] == scout + plated, `parts moved {moved[1]}`)
		local bars, enabled = 0, 0
		for _, o in made do
			if o.ClassName == "BillboardGui" then
				bars += 1
				enabled += (if o.Enabled then 1 else 0)
			end
		end
		t.expect(bars == DefenceDrones.BARS and enabled == 1, "only the plated bleeds a bar")
		drones.render({ enemies = {} }) -- both leave: the parts park, the bar frees
		t.expect(moved[2] == scout + plated, "the two bodies park")
		drones.render({ enemies = { { id = 9, typeId = "mite", d = 5, hp = 1, maxHp = 2 } } })
		local reEnabled = 0
		for _, o in made do
			if o.ClassName == "BillboardGui" and o.Enabled then
				reEnabled += 1
			end
		end
		t.expect(reEnabled == 1, "the freed bar serves the mite")
	end)

	t.test(
		"a shipped critter mesh replaces the parts, feet on the seam, bar over its head",
		function()
			local rbx = fakeRbx()
			local mesh = { Size = { X = 2, Y = 2.5, Z = 3 } }
			function mesh:Clone()
				return rbx.Instance.new("MeshPart")
			end
			local template = {}
			function template:FindFirstChildWhichIsA(class: string)
				return if class == "BasePart" then mesh else nil
			end
			local models = {}
			function models:FindFirstChild(name: string)
				return if name == "scout" or name == "glider" then template else nil
			end
			for typeId, look in DefenceDrones.LOOK do
				t.expect(
					type(look.height) == "number" and look.height > 0,
					`{typeId} has a mesh height`
				)
			end
			local scout = DefenceDrones.LOOK.scout
			local body = DefenceDrones.build(scout, rbx, "scout", models)
			t.expect(
				#body.parts == 1 and body.parts[1].part.ClassName == "MeshPart",
				"one mesh part"
			)
			local size = body.parts[1].part.Size
			t.expect(math.abs(size[2] - scout.height) < 1e-6, "scaled to the look's height")
			t.expect(math.abs(size[1] / size[3] - 2 / 3) < 1e-6, "proportions kept")
			local lift = body.parts[1].offset.root -- CFrame.new(0, dy, 0) before the turn
			t.expect(lift[3] + scout.lift == scout.height / 2, "feet on the seam")
			t.expect(body.barY == scout.height / 2 + 1, "bar just over the head")
			local glider = DefenceDrones.build(DefenceDrones.LOOK.glider, rbx, "glider", models)
			t.expect(glider.parts[1].offset.root[3] == 0, "a flier keeps its lift")
			local plated = DefenceDrones.build(DefenceDrones.LOOK.plated, rbx, "plated", models)
			t.expect(
				#plated.parts == #DefenceDrones.LOOK.plated.parts,
				"no mesh shipped: the parts"
			)
			t.expect(plated.barY == DefenceDrones.LOOK.plated.bar, "and the parts' bar")
		end
	)

	t.test("drones march on the arena where it was built, not the world origin", function()
		local rbx = fakeRbx()
		local look = DefenceDrones.LOOK.scout
		local bare = DefenceDrones.frame(look, DefenceLayout, rbx, "main", 10)
		t.expect(bare[1] == "look", "no origin: the plateau-local frame")
		local pivot = rbx.CFrame.new(160, 98, -180)
		local placed = DefenceDrones.frame(look, DefenceLayout, rbx, "main", 10, pivot)
		t.expect(placed.root == pivot and placed.offset[1] == "look", "the arena pivot carries it")
		local seen = {}
		local drones = DefenceDrones.mount({}, {
			rbx = rbx,
			parent = rbx.Instance.new("Folder"),
			layout = DefenceLayout,
			origin = function()
				return pivot
			end,
			bulkMove = function(_, cframes)
				seen = cframes
			end,
		})
		drones.render({ enemies = { { id = 1, typeId = "mite", d = 5, hp = 2, maxHp = 2 } } })
		t.expect(seen[1].root.root == pivot, "render moves bodies under the pivot")
	end)
	t.test(
		"a rigged critter moves each segment by its walk, and a hit plays the hit clip",
		function()
			local Q = { 0, 0, 0, 0, 0, 0, 1 }
			local rig = {
				height = 2,
				segments = {
					Body = { centre = { 0, 0, 0 }, pivot = { 0, 0, 0 } },
					Foot = { centre = { 0, -1, 0 }, pivot = { 0, -0.5, 0 } },
				},
				clips = {
					walk = {
						fps = 2,
						loop = true,
						frames = { { Foot = Q }, { Foot = { 0, 0, 1, 0, 0, 0, 1 } }, { Foot = Q } },
					},
					hit = {
						fps = 2,
						loop = false,
						frames = { { Body = Q }, { Body = { 0, 0, -1, 0, 0, 0, 1 } } },
					},
				},
			}
			local function part(name: string)
				local p = roblox.Instance.new("Part")
				p.Name, p.Size = name, roblox.Vector3.new(1, 1, 1)
				return p
			end
			local template = roblox.Instance.new("Model")
			part("Body").Parent, part("Foot").Parent = template, template
			local models = roblox.Instance.new("Folder")
			template.Name, template.Parent = "scout", models
			local clock, moved = 0, {}
			local drones = DefenceDrones.mount({}, {
				rbx = roblox,
				parent = roblox.Instance.new("Folder"),
				layout = DefenceLayout,
				models = models,
				clips = CritterClips,
				rigs = function(typeId: string)
					return if typeId == "scout" then rig else nil
				end,
				now = function()
					return clock
				end,
				bulkMove = function(parts, cframes)
					moved = {}
					for i, p in parts do
						moved[p.Name] = cframes[i]
					end
				end,
			})
			local function at(hp: number)
				drones.render({
					enemies = { { id = 0, typeId = "scout", d = 10, hp = hp, maxHp = 40 } },
				})
				return moved.Foot, moved.Body
			end
			local k = DefenceDrones.LOOK.scout.height / rig.height
			local foot0, body0 = at(40)
			t.expect(foot0 ~= nil and body0 ~= nil, "one part per segment")
			t.expect(
				math.abs((foot0.Position - body0.Position).Magnitude - k) < 1e-3,
				"the foot sits a scaled stud below"
			)
			clock = 0.5 -- the walk's peak: the foot swings forward 1 * k
			local foot1, body1 = at(40)
			t.expect(
				math.abs((foot1.Position - foot0.Position).Magnitude - k) < 1e-3,
				"the foot steps"
			)
			t.expect(
				(body1.Position - body0.Position).Magnitude < 1e-3,
				"the body holds still in the walk"
			)
			local _, hit = at(30) -- damage: the hit clip starts at its rest frame
			clock = 0.75 -- halfway through the half-second hit
			local _, recoil = at(30)
			t.expect(
				math.abs((recoil.Position - hit.Position).Magnitude - k / 2) < 1e-3,
				"the body recoils on a hit"
			)
		end
	)
end
