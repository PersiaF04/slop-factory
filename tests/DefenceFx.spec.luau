-- Defence combat feel (#1611 redesign): the state diff names events, the shooter picks the
-- nearest in-range tower, and pools fire only for what happened.
local Defence = require("../templates/simulator/src/shared/Defence")
local DefenceFx = require("../templates/simulator/src/client/DefenceFx")
local DefenceLayout = require("../templates/simulator/src/shared/DefenceLayout")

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

local function fakeFx(rbx)
	return {
		lease = function(_kind: string)
			return rbx.Instance.new("Highlight")
		end,
		release = function(h: any)
			h.Enabled = false
		end,
		particles = function(em: any, n: number)
			em:Emit(n)
			return n
		end,
	}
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
		t.expect(DefenceFx.shooter(towers, "main", 70) == nil, "nothing reaches")
	end)

	t.test("a render fires the pools: flash + shake on a boss hit, pop on a kill", function()
		local rbx, made = fakeRbx()
		local parent = rbx.Instance.new("Folder")
		local shakes = {}
		local played = {}
		local fx = DefenceFx.mount({}, {
			rbx = rbx,
			parent = parent,
			layout = DefenceLayout,
			towerSpec = Defence.TOWERS,
			isBoss = Defence.isBoss,
			fx = fakeFx(rbx),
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
			if o.ClassName == "Highlight" and o.Enabled then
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

	t.test("the last two build seconds before a boss wave sound the warning once", function()
		local rbx = fakeRbx()
		local parent = rbx.Instance.new("Folder")
		local played = {}
		local fx = DefenceFx.mount({}, {
			rbx = rbx,
			parent = parent,
			layout = DefenceLayout,
			towerSpec = Defence.TOWERS,
			isBoss = Defence.isBoss,
			fx = fakeFx(rbx),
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
end
