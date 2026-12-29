-- Zone transitions (#1142): a first read only sets the sky; a crossing grades it, plays the
-- card and punches as it lands; the token keeps one card and plays only the latest band next.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local SkyBands = require("../templates/simulator/src/shared/SkyBands")
local Slots = require("../templates/simulator/src/shared/Slots")
local Theme = require("../templates/simulator/src/shared/Theme")
local ZoneTransition = require("../templates/simulator/src/client/ui/ZoneTransition")

local config = luau.load(fs.readFile("games/kite-rush/Config.luau"))()
local bands = SkyBands.list(config)

local function rig()
	local lighting = roblox.Instance.new("Folder")
	roblox.Instance.new("Atmosphere").Parent = lighting
	local log = { tweens = {}, punches = {}, waits = {}, y = nil :: number? }
	local zt = ZoneTransition.new({
		motion = {
			tween = function(inst, name, goal)
				local tw: any = { inst = inst, name = name, Completed = {} }
				function tw.Completed.Once(_, fn)
					tw.finish = function()
						for k, v in goal do
							inst[k] = v
						end
						fn()
					end
				end
				table.insert(log.tweens, tw)
				return tw
			end,
		},
		camera = {
			punch = function(d)
				table.insert(log.punches, d)
			end,
		},
		layer = roblox.Instance.new("ScreenGui"),
		place = function() end,
		sky = SkyBands,
		config = config,
		lighting = lighting,
		tokens = Theme,
		phone = function()
			return true
		end,
		position = function()
			return if log.y then roblox.Vector3.new(0, log.y, 0) else nil
		end,
		inRun = function()
			return log.running or false
		end,
		delay = function(_, fn)
			table.insert(log.waits, fn)
		end,
		rbx = roblox,
	})
	function log.count(name: string): number
		local n = 0
		for _, tw in log.tweens do
			n += if tw.name == name then 1 else 0
		end
		return n
	end
	function log.sweep() -- finish the newest card sweep
		for n = #log.tweens, 1, -1 do
			if log.tweens[n].name == "wipe" then
				return log.tweens[n].finish()
			end
		end
	end
	function log.to(band: number?)
		log.y = if band then bands[band].floor + 20 else nil
		zt.step()
	end
	return zt, log
end

return function(t)
	t.test("a crossing grades the sky, plays the card and punches as it lands", function()
		local zt, log = rig()
		log.to(nil) -- no root yet
		log.to(1)
		t.expect(log.count("grade") == 1 and log.count("wipe") == 0, "first read: sky only")
		log.to(5)
		local title = zt.card.face:FindFirstChild("heading")
		t.expect(title.Text == config.zones[5].name and log.count("grade") == 2, title.Text)
		t.expect(zt.card.card.Visible and #log.punches == 0, "the punch waits for the landing")
		log.sweep()
		t.expect(log.punches[1] == ZoneTransition.PUNCH, "landed: punch")
		log.waits[1]()
		log.sweep()
		t.expect(not zt.card.card.Visible, "swept out")
		log.to(nil) -- a respawn: the next read only sets the sky again
		log.to(2)
		t.expect(log.count("wipe") == 2 and log.count("grade") == 3, "no card after a respawn")
	end)

	t.test("the token: one card at a time, then only the latest band", function()
		local zt, log = rig()
		log.to(1)
		log.to(2)
		log.to(3) -- mid-card: no second card
		log.to(4)
		t.expect(log.count("wipe") == 1 and log.count("grade") == 2, "one card in flight")
		log.sweep()
		log.waits[1]()
		log.sweep()
		local title = zt.card.face:FindFirstChild("heading")
		t.expect(zt.card.card.Visible and title.Text == config.zones[4].name, "band 4 only")
		t.expect(log.count("grade") == 3, "the sky follows the band played")
	end)

	t.test("a session crosses bands silently; the close re-seeds the sky (#1915)", function()
		local _, log = rig()
		log.to(2) -- seeded in the plaza's band
		t.expect(log.count("wipe") == 0 and log.count("grade") == 1, "quiet seed")
		log.running = true -- lobby through result: the session attribute is on
		log.to(5) -- the race tube rides its high band
		log.to(1) -- the disarm parks the racer back down
		t.expect(log.count("wipe") == 0, "no card over the session's crossings")
		log.running = false -- "closed": the attr clears, the sky re-seeds
		log.to(1)
		t.expect(log.count("wipe") == 0, "the close re-seeds, still no card")
		log.to(4)
		t.expect(log.count("wipe") == 1, "a real crossing after plays again")
	end)

	t.test("every Kite Rush zone name fits the card's measured slot", function()
		for _, zone in config.zones do
			t.expect(#zone.name <= Slots.zoneCard.text[1], `{zone.name} is too long`)
		end
	end)

	t.test("the simulator client wires it on Heartbeat with the one camera owner", function()
		local client = fs.readFile("templates/simulator/src/client/init.client.luau")
		t.expect(
			string.find(client, "Heartbeat:Connect(require(script.ui.ZoneTransition)", 1, true)
		)
		t.expect(string.find(client, "camera = env.camera,", 1, true), "through env.camera")
		t.expect(string.find(client, "Fit.apply(card, Slots.zoneCard)", 1, true), "in its slot")
		t.expect(string.find(client, "SkyBands).pads(workspace:GetAttributes())", 1, true), "pads")
		local server = fs.readFile("templates/simulator/src/server/init.server.luau")
		t.expect(string.find(server, "workspace:SetAttribute(`SkyPad{n}`", 1, true), "published")
	end)
end
