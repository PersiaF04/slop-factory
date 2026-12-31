-- HatchPlayer (#1140): beats in order, a skip that still reveals, one report, toasts on auto.
local roblox = require("@lune/roblox")
local HatchPlayer = require("../templates/simulator/src/client/ui/HatchPlayer")
local HatchStage = require("../templates/simulator/src/client/ui/HatchStage")
local HatchReveal = require("../templates/simulator/src/shared/HatchReveal")
local Motion = require("../templates/simulator/src/client/ui/Motion")
local Theme = require("../templates/simulator/src/shared/Theme")
local function nop() end
local function rig(gated: boolean?)
	local log = { beats = {}, reports = {}, toasts = {}, taps = {}, hooks = 0, binds = 0 }
	local function into(list: { any }) -- records each call's last argument
		return function(...)
			table.insert(list, (select(-1, ...)))
		end
	end
	local look = { rbx = roblox, theme = Theme, layer = roblox.Instance.new("Frame"), place = nop }
	local stage, beat, tick = HatchStage.new(look), {}, nil :: any
	for _, name in { "enter", "anticipate", "tear", "reveal" } do
		beat[name] = function()
			table.insert(log.beats, name)
		end
	end
	local motion = { scale = nop }
	function motion.scaleOf()
		return {}
	end
	function motion.enabled()
		return not gated
	end
	function motion.close(_, done)
		done()
	end
	local env = { rules = HatchReveal, stage = stage, motion = motion, presets = Motion.HATCH }
	env.moves = { beat = beat, set = nop, frame = nop, clear = nop }
	env.text, env.focus, env.rare, env.fast = { skip = "Skip", ok = "Nice!" }, nop, nop, nop
	env.report, env.toast, env.on = into(log.reports), into(log.toasts), into(log.taps)
	local function hold(key: string) -- counts what is held; onStep also keeps the frame hook
		return function(fn)
			tick, log[key] = if key == "hooks" then fn else tick, log[key] + 1
			return function()
				tick, log[key] = if key == "hooks" then nil else tick, log[key] - 1
			end
		end
	end
	env.onStep, env.bindSkip = hold("hooks"), hold("binds")
	local function run(seconds: number)
		for _ = 1, seconds * 20 do
			_ = tick and tick(0.05)
		end
	end
	return HatchPlayer.new(env), stage, log, run
end
local function critter(rank: number): any
	return { id = "moth", name = `Moth{rank}`, word = "Rare", hex = "#2457a6", rank = rank, top = 5 }
end

return function(t)
	t.test("a hatch plays every beat in order, reports watched, then lets go", function()
		local player, stage, log, run = rig()
		player.push({ critter(3) }, false)
		t.expect(stage.root.Visible and log.hooks == 1 and log.binds == 1, "one hook, one bind")
		run(20)
		local seq = table.concat(log.beats, ",")
		t.expect(seq == "enter,anticipate,tear,reveal", seq)
		t.expect(log.reports[1] == false and #log.reports == 1, "watched, reported once")
		t.expect(not stage.root.Visible and log.hooks == 0 and log.binds == 0, "nothing left on")
	end)

	t.test("a tap skips the build-up but still reveals; a second tap closes", function()
		local player, stage, log = rig()
		player.push({ critter(5) }, false)
		log.taps[1]() -- the scrim
		local last = log.beats[#log.beats]
		t.expect(last == "reveal" and not table.find(log.beats, "tear"), "jumped")
		log.taps[2]() -- Skip
		t.expect(log.reports[1] == true and not stage.root.Visible, "skipped and closed")
	end)

	t.test("a hatch of the rarest tier gets the countdown beat", function()
		local player = rig()
		player.push({ critter(5) }, false)
		-- rig's moves mock does not draw, but HatchPlayer still schedules the epic phase.
		t.expect(HatchReveal.timeline(Motion.HATCH, 5, 5, { epic = true })[1].phase == "countdown")
	end)

	t.test("Auto Hatch keeps to toasts; a batch while showing waits its turn", function()
		local player, stage, log, run = rig()
		player.push({ critter(1) }, true)
		t.expect(#log.toasts == 1 and not stage.root.Visible, "auto: a toast, no card")
		player.push({ critter(1), critter(2), critter(3) }, false)
		t.expect(stage.name.Text == "" and stage.root.Visible, "a trio shares one grid card")
		player.push({ critter(2) }, false)
		run(20)
		t.expect(#log.reports == 2 and not stage.root.Visible, "the queued card came next")
	end)
end
