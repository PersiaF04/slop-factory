-- Defence combat feel (#1611 redesign): the state diff names events, the shooter picks the
-- nearest in-range tower, and pools fire only for what happened.
local Defence = require("../templates/simulator/src/shared/Defence")
local DefenceFx = require("../templates/simulator/src/client/DefenceFx")
local DefenceLayout = require("../templates/simulator/src/shared/DefenceLayout")
local FxPool = require("../templates/simulator/src/client/ui/FxPool")

-- The real FxPool on the fake rbx, motion on: its budget is what the feel layer spends.
local function pool(rbx: any, lite: boolean?)
	local on = function()
		return true
	end
	local motion = {
		enabled = on,
		lite = function()
			return lite == true
		end,
	}
	return FxPool.new({ Instance = rbx.Instance, motion = motion })
end

local function fakeRbx()
	local made = {}
	local rbx = {}
	rbx.Instance = {}
	function rbx.Instance.new(class: string)
		local o = { ClassName = class, children = {} }
		if class == "ParticleEmitter" then
			function o:Emit(n)
				o.emitted = (o.emitted or 0) + n
			end
		end
		if class == "AudioPlayer" then
			function o:Play()
				o.played = true
			end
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
			return { X = x, Y = y, Z = z }
		end,
	}
	rbx.Color3 = {
		fromHex = function(hex)
			return hex
		end,
	}
	rbx.ColorSequence = {
		new = function(c)
			return c
		end,
	}
	rbx.NumberRange = {
		new = function(n)
			return n
		end,
	}
	rbx.CFrame = {
		new = function(...)
			return { ... }
		end,
	}
	rbx.UDim2 = {
		new = function(...)
			return { ... }
		end,
	}
	return rbx, made
end

return function(t)
	t.test("the diff names hits, kills, leaks, the boss intro and Anchor damage", function()
		local last = {
			lives = 20,
			enemies = {
				{ id = 1, typeId = "scout", d = 5, hp = 40, maxHp = 40 },
				{ id = 2, typeId = "mite", d = 8, hp = 10, maxHp = 10 },
			},
		}
		local state = {
			lives = 19,
			enemies = {
				{ id = 1, typeId = "scout", d = 7, hp = 30, maxHp = 40 },
				{ id = 3, typeId = "walker", d = 0, hp = 500, maxHp = 500, boss = true },
			},
		}
		local kinds = {}
		for _, ev in DefenceFx.events(last, state) do
			kinds[ev.kind] = (kinds[ev.kind] or 0) + 1
		end
		t.expect(kinds.hit == 1, "the scout's hp drop is a hit")
		t.expect(kinds.leak == 1, "the mite reached the Anchor while lives fell")
		t.expect(kinds.boss == 1, "the walker's first sight is its intro")
		t.expect(kinds.anchor == 1, "the lives drop is Anchor damage")
		local kills = DefenceFx.events(last, {
			lives = 20,
			enemies = { last.enemies[1] },
		})
		t.expect(kills[1].kind == "kill", "a gone id with lives held is a kill")
		t.expect(#DefenceFx.events(nil, state) == 1, "first push only greets the boss")
	end)

	t.test("the volley end is the nearest in-range tower", function()
		local towers = {
			spec = Defence.TOWERS,
			list = {
				{ seq = 1, towerId = "leaf_glider", dist = 40 }, -- range 28
				{ seq = 2, towerId = "puff_sprite", dist = 20 }, -- range 16
			},
		}
		local best = DefenceFx.shooter(towers, "main", 22)
		t.expect(best ~= nil and best.seq == 2, "the sprite is nearest in range")
		t.expect(
			DefenceFx.shooter(towers, "main", 44) == ({ towers.list[1] })[1],
			"the glider's long arm"
		)
		t.expect(DefenceFx.shooter(towers, "main", 80) == nil, "nothing reaches")
	end)

	t.test("a render fires the pools: flash + shake on a boss hit, pop on a kill", function()
		local rbx, made = fakeRbx()
		local parent = rbx.Instance.new("Folder")
		local shakes = {}
		local played = {}
		local fx = DefenceFx.mount({}, {
			rbx = rbx,
			parent = parent,
			fx = pool(rbx),
			layout = DefenceLayout,
			towerSpec = Defence.TOWERS,
			isBoss = Defence.isBoss,
			camera = {
				shake = function(deg)
					table.insert(shakes, deg)
				end,
			},
			sfx = function(cue)
				table.insert(played, cue)
				return "rbxassetid://1"
			end,
			now = function()
				return 100
			end,
			adornee = function(id)
				return { drone = id }
			end,
			delay = function(_s: number, _fn: () -> ()) end,
		})
		fx.render({
			phase = "wave",
			lives = 20,
			wave = 5,
			enemies = {
				{ id = 1, typeId = "walker", d = 4, hp = 500, maxHp = 500, boss = true },
			},
			towers = { { seq = 1, towerId = "thunder_ray", dist = 6 } },
		})
		t.expect(shakes[1] == 0.8, "the walker's intro wobbles")
		fx.render({
			phase = "wave",
			lives = 20,
			wave = 5,
			enemies = { { id = 1, typeId = "walker", d = 6, hp = 400, maxHp = 500, boss = true } },
			towers = { { seq = 1, towerId = "thunder_ray", dist = 6 } },
		})
		t.expect(shakes[2] == 0.6, "a boss hit shakes 0.6")
		local flashes = 0
		for _, o in made do
			if o.ClassName == "Highlight" and o.Parent == parent and o.Adornee then
				flashes += 1
			end
		end
		t.expect(flashes >= 1, "the hit flash lit")
		fx.render({ phase = "wave", lives = 20, wave = 5, enemies = {}, towers = {} })
		local emitted = 0
		for _, o in made do
			if o.ClassName == "ParticleEmitter" and o.emitted then
				emitted += o.emitted
			end
		end
		t.expect(emitted >= 4, "the kill popped coins")
		t.expect(table.find(played, "bassBoom") ~= nil, "the boss horn sounded")
		t.expect(table.find(played, "kazooFanfare") ~= nil, "the kill sting sounded")
	end)

	t.test("hit flashes lease from FxPool: none under Lite, never past its budget", function()
		for _, lite in { true, false } do
			local rbx, made = fakeRbx()
			local parent = rbx.Instance.new("Folder")
			local fx = DefenceFx.mount({}, {
				rbx = rbx,
				parent = parent,
				fx = pool(rbx, lite),
				layout = DefenceLayout,
				towerSpec = Defence.TOWERS,
				adornee = function(id)
					return { drone = id }
				end,
				delay = function(_s: number, _fn: () -> ()) end,
			})
			local before, after = {}, {}
			for id = 1, 8 do
				table.insert(before, { id = id, typeId = "walker", d = 4, hp = 9, maxHp = 9 })
				table.insert(after, { id = id, typeId = "walker", d = 5, hp = 8, maxHp = 9 })
			end
			fx.render({ phase = "wave", lives = 20, wave = 1, enemies = before, towers = {} })
			fx.render({ phase = "wave", lives = 20, wave = 1, enemies = after, towers = {} })
			local lit = 0
			for _, o in made do
				lit += if o.ClassName == "Highlight" and o.Parent == parent then 1 else 0
			end
			local want = if lite then 0 else FxPool.BUDGET.highlight
			t.expect(lit == want, `lite={lite}: {lit} flashes, want {want}`)
		end
	end)

	t.test("the last two build seconds before a boss wave sound the warning once", function()
		local rbx = fakeRbx()
		local parent = rbx.Instance.new("Folder")
		local played = {}
		local fx = DefenceFx.mount({}, {
			rbx = rbx,
			parent = parent,
			fx = pool(rbx),
			layout = DefenceLayout,
			towerSpec = Defence.TOWERS,
			isBoss = Defence.isBoss,
			sfx = function(cue)
				table.insert(played, cue)
				return "rbxassetid://1"
			end,
			now = function()
				return 50
			end,
			delay = function(_s: number, _fn: () -> ()) end,
		})
		local state =
			{ phase = "build", wave = 4, left = 1.5, lives = 20, enemies = {}, towers = {} }
		fx.render(state)
		fx.render(state)
		t.expect(#played == 1, "one horn for the warning window")
		local plain =
			{ phase = "build", wave = 3, left = 1.5, lives = 20, enemies = {}, towers = {} }
		fx.render(plain)
		t.expect(#played == 1, "a non-boss wave stays quiet")
	end)

	t.test("effects land on the arena where it was built, not the world origin", function()
		local rbx, made = fakeRbx()
		local parent = rbx.Instance.new("Folder")
		local shift = { X = 160, Y = 98, Z = -180 }
		local origin = {
			PointToWorldSpace = function(_, p)
				return { X = p.X + shift.X, Y = p.Y + shift.Y, Z = p.Z + shift.Z }
			end,
		}
		local fx = DefenceFx.mount({}, {
			rbx = rbx,
			parent = parent,
			fx = pool(rbx),
			layout = DefenceLayout,
			towerSpec = Defence.TOWERS,
			sfx = function()
				return "rbxassetid://1"
			end,
			now = function()
				return 100
			end,
			delay = function(_s: number, _fn: () -> ()) end,
			origin = function()
				return origin
			end,
		})
		local towers = { { seq = 1, towerId = "thunder_ray", dist = 6 } }
		fx.render({
			phase = "wave",
			lives = 20,
			wave = 1,
			enemies = { { id = 1, typeId = "scout", d = 6, hp = 10, maxHp = 10 } },
			towers = towers,
		})
		fx.render({
			phase = "wave",
			lives = 20,
			wave = 1,
			enemies = { { id = 1, typeId = "scout", d = 7, hp = 5, maxHp = 10 } },
			towers = towers,
		})
		fx.render({ phase = "wave", lives = 20, wave = 1, enemies = {}, towers = towers })
		local x, z = DefenceLayout.at("main", 7)
		local popped, beamed = false, false
		for _, o in made do
			local p = o.Position
			if o.ClassName == "Part" and p and p.Y == 3 + shift.Y then
				popped = popped or (p.X == x + shift.X and p.Z == z + shift.Z)
			end
			local w = o.WorldPosition
			if o.ClassName == "Attachment" and w and w.Y == 3 + shift.Y then
				beamed = true
			end
		end
		t.expect(popped, "the kill pop and its sound sit over the arena's seam")
		t.expect(beamed, "the volley beam ends are on the arena too")
	end)

	t.test("tower hit flash pulses on hp drop, releases after FLASH_SECONDS", function()
		t.expect(DefenceFx.flashActive(0, 0) and DefenceFx.flashActive(0, 0.11), "flash active")
		t.expect(
			not DefenceFx.flashActive(0, DefenceFx.FLASH_SECONDS)
				and not DefenceFx.flashActive(nil, 0),
			"ended"
		)
		local rbx, made = fakeRbx()
		local parent, stand, pending = rbx.Instance.new("Folder"), { tower = "u1" }, {}
		local ex, ez = DefenceLayout.at("main", 12)
		local fx = DefenceFx.mount({}, {
			rbx = rbx,
			parent = parent,
			fx = pool(rbx),
			layout = DefenceLayout,
			towerSpec = Defence.TOWERS,
			towerAdornee = function(uid)
				return if uid == "u1" then stand else nil
			end,
			delay = function(_, fn)
				table.insert(pending, fn)
			end,
		})
		local towers = { { seq = 1, uid = "u1", towerId = "thunder_ray", x = ex + 4, z = ez } }
		local function push(hp: number)
			fx.render({
				phase = "wave",
				lives = 20,
				wave = 1,
				enemies = { { id = 1, typeId = "scout", d = 12, hp = hp, maxHp = 20 } },
				towers = towers,
			})
		end
		push(20)
		push(10)
		local towerHl
		for _, o in made do
			if o.ClassName == "Highlight" and o.Adornee == stand then
				towerHl = o
			end
		end
		t.expect(towerHl and towerHl.FillColor == DefenceFx.VOLLEY.thunder_ray.color, "flashed")
		for _, fn in pending do
			fn()
		end
		t.expect(towerHl.Parent == nil and towerHl.Adornee == nil, "tower flash released")
	end)

	t.test("drone death bursts scale for bosses and skip on env.motion.lite()", function()
		t.expect(DefenceFx.burstCount(false, false) == 4 and DefenceFx.burstCount(true, false) == 8)
		t.expect(DefenceFx.burstCount(true, true) == 0, "lite skips bursts")
		for _, lite in { true, false } do
			local rbx, made = fakeRbx()
			local liteFn = function()
				return lite
			end
			local fx = DefenceFx.mount({ motion = { lite = liteFn } }, {
				rbx = rbx,
				parent = rbx.Instance.new("Folder"),
				fx = pool(rbx, false),
				layout = DefenceLayout,
				towerSpec = Defence.TOWERS,
				delay = function() end,
			})
			fx.render({
				phase = "wave",
				lives = 20,
				wave = 5,
				enemies = {
					{ id = 1, typeId = "walker", d = 4, hp = 10, maxHp = 500, boss = true },
				},
				towers = {},
			})
			fx.render({ phase = "wave", lives = 20, wave = 5, enemies = {}, towers = {} })
			local emitted = 0
			for _, o in made do
				emitted += if o.ClassName == "ParticleEmitter" then (o.emitted or 0) else 0
			end
			t.expect(emitted == (if lite then 0 else 8), `lite={lite}: emitted {emitted}`)
		end
	end)
end
