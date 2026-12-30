-- Kite Dive's HUD (#1167): DiveSync drives it. "start" starts the flight, shows the meter and
-- arms the button; "ring" counts on the meter; the meter reads rings and speed, then the
-- server's grade; "end" hands the result to the card (none when cancelled); init.client only
-- mounts it, inside its spec block.
local DiveHud = require("../templates/simulator/src/client/ui/DiveHud")
local DivePaper = require("../templates/simulator/src/client/ui/DivePaper")
local DiveScore = require("../templates/simulator/src/shared/DiveScore")
local FakeUi = require("./FakeUi")
local Slots = require("../templates/simulator/src/shared/Slots")
local Theme = require("../templates/simulator/src/shared/Theme")
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local ComboMeter = require("../templates/simulator/src/shared/ComboMeter")

local function rig()
	local rbx, _, instance = FakeUi.world()
	rbx.NumberSequenceKeypoint = roblox.NumberSequenceKeypoint
	rbx.TweenInfo = {
		new = function(time: number)
			return { time = time }
		end,
	}
	local hud, sync = instance("ScreenGui"), FakeUi.signal()
	local w =
		{ calls = {}, results = {}, cues = {}, punches = {}, steps = {}, speed = 0, height = 500 }
	w.drains = {} -- the cooldown ring's tweens, as { inst, time, goal }
	local function log(name)
		return function(x)
			table.insert(w.calls, name)
			w[name] = if x == nil then true else x
		end
	end
	local flight =
		{ start = log("start"), ring = log("ring"), flare = log("flare"), stop = log("stop") }
	function flight.reading()
		return w.speed, w.height
	end
	local spec = {
		rings = { count = 6 },
		flare = { perfect = { 45, 75 }, good = { 25, 120 } },
		cooldown = 15,
	}
	DiveHud.start({
		spec = spec,
		text = DiveScore.TEXT,
		rbx = rbx,
		slots = Slots,
		fit = function(node, slot)
			node.slot = slot
		end,
		layer = function()
			return hud
		end,
		motion = { scale = function() end },
		Theme = Theme,
		phone = function()
			return true
		end,
		flight = flight,
		top = 150,
		sync = { OnClientEvent = sync },
		button = { arm = log("arm"), disarm = log("disarm"), cue = log("cue") },
		band = {
			show = log("bandShow"),
			hide = log("bandHide"),
			step = function(h) -- the real DiveBand's window rule
				table.insert(w.steps, h)
				local p, g = spec.flare.perfect, spec.flare.good
				return if h >= p[1] and h <= p[2]
					then "perfect"
					elseif h >= g[1] and h <= g[2] then "good"
					else nil
			end,
		},
		onFrame = function(fn)
			w.frame = fn
			return function()
				w.frame = nil
			end
		end,
		cue = function(name)
			table.insert(w.cues, name)
		end,
		delay = function(_, fn)
			w.timer = fn
		end,
		cameraFx = {
			punch = function(d)
				table.insert(w.punches, d)
			end,
			shake = function(d)
				w.shook = d
			end,
		},
		Paper = DivePaper,
		iconArt = require("../templates/simulator/src/client/ui/IconArt"),
		icons = require("../templates/simulator/src/shared/Icons"),
		Ring = require("../templates/simulator/src/client/ui/ComboRing"),
		ringRules = ComboMeter,
		tweens = {
			Create = function(_, inst, info, goal)
				table.insert(w.drains, { inst = inst, time = info.time, goal = goal })
				return { Play = function() end, Cancel = function() end }
			end,
		},
		Card = {
			new = function()
				return { hide = log("hide"), result = log("result"), board = log("board") }
			end,
		},
	})
	w.sync, w.meter = sync, hud:FindFirstChild("DiveMeter")
	function w.text()
		return w.meter:FindFirstChildOfClass("TextLabel").Text
	end
	return w
end

return function(t)
	t.test("a dive shows the meter at its slot, counts rings and reads the speed", function()
		local w = rig()
		t.expect(not w.meter.Visible and w.meter.slot == Slots.diveMeter, "hidden, at its slot")
		w.sync:Fire(
			"start",
			{ seed = 1, drop = { x = 0, y = 900, z = 0 }, land = { x = 0, y = 0, z = 0 } }
		)
		t.expect(w.start.seed == 1 and w.meter.Visible and w.arm and w.hide, "started and armed")
		t.expect(w.bandShow == 900, "the strip shows, its top the drop's height")
		w.sync:Fire("ring", 2)
		w.speed, w.height = 112.6, 60
		w.frame()
		t.expect(w.ring == 2 and w.text() == "Rings 1/6 · 112 studs/s", w.text())
		t.expect(w.cue == true, "inside the Perfect band: the button is cued")
		t.expect(w.steps[1] == 60, "the gauge tracks the altitude")
		w.height = 300
		w.frame()
		t.expect(w.cue == false, "above it: not")
		t.expect(w.steps[2] == 300, "every frame steps the gauge")
	end)

	t.test("the server's grade, then the result to the card; a cancel shows none", function()
		local w = rig()
		w.sync:Fire("start", {})
		w.sync:Fire("flare", "good")
		w.frame()
		t.expect(w.flare and w.text() == "Good flare", "graded by the server")
		w.sync:Fire("end", { grade = "good", rings = 2, of = 6, landed = true, breeze = 9 })
		t.expect(w.result.breeze == 9 and not w.meter.Visible and w.frame == nil, "done")
		t.expect(
			w.stop and w.disarm and w.bandHide and table.find(w.cues, "levelUp"),
			"stopped, strip hidden, cheered"
		)
		t.expect(w.punches[1] == 6 and w.shook == 0.6, "CameraFx: the drop's punch, a touchdown")
		w.sync:Fire("board", { { name = "ana", score = 1 } })
		t.expect(w.board[1].name == "ana", "the board goes to the card")
		w.sync:Fire("wait", 9)
		t.expect(w.meter.Visible and w.text() == "Dive again in 9s", "the pad's cooldown")
		local ring = w.meter:FindFirstChild("Glide"):FindFirstChild("TimerRing")
		t.expect(ring.Visible and #w.drains == 2, "the glide medallion's ring drains it (#1199)")
		t.expect(w.drains[1].time + w.drains[2].time == 9, "over the server's 9 s left")
		w.timer()
		t.expect(not w.meter.Visible and not ring.Visible, "for a moment")
		local again = rig()
		again.sync:Fire("start", {})
		again.sync:Fire("end", { cancelled = "too fast" })
		t.expect(again.result == nil and again.stop and not again.meter.Visible, "no card")
	end)

	t.test("init.client mounts the dive inside its spec block, with no main-chunk local", function()
		local client = fs.readFile("templates/simulator/src/client/init.client.luau")
		local block = string.match(client, "\nif %(Config :: any%)%.dive then\n(.-)\nend\n")
		t.expect(block and string.find(block, "require(script.ui.DiveMount)", 1, true), "mounted")
		t.expect(not string.find(block or "", "\nlocal ", 1, true), "nothing at the top level")
	end)
end
