-- The AFK island's client HUD (#972): the visit clock, the chest ladder, the free-spin
-- clock, the stay nudge and the way home all mirror the server's attributes; the buttons
-- only send intents; AfkSync lands the join-away pay and prizes on the notice line.
local roblox = require("@lune/roblox")
local AfkHud = require("../templates/simulator/src/client/AfkHud")
local Rules = require("../templates/simulator/src/shared/Rules")
local Slots = require("../templates/simulator/src/shared/Slots")

local CONFIG = {
	theme = { accent = "#ffd43b" },
	train = { currency = "Breeze" },
}

local function rig()
	local fired, syncs = {}, {}
	local function remote(name)
		return {
			FireServer = function(_, ...)
				table.insert(fired, { name = name, args = { ... } })
			end,
			OnClientEvent = {
				Connect = function(_, fn)
					table.insert(syncs, fn)
				end,
			},
		}
	end
	local store = {}
	local remotes = {
		WaitForChild = function(_, name)
			if not store[name] then
				store[name] = remote(name)
			end
			return store[name]
		end,
	}
	local player = roblox.Instance.new("Model")
	local into = roblox.Instance.new("Folder")
	local watchers, taps = {}, {}
	local hud = AfkHud.start({
		config = CONFIG,
		rules = Rules,
		slots = Slots,
		rbx = {
			Instance = roblox.Instance,
			UDim2 = roblox.UDim2,
			UDim = roblox.UDim,
			Vector2 = roblox.Vector2,
			Color3 = roblox.Color3,
			Enum = roblox.Enum,
		},
		player = player,
		remotes = remotes,
		into = into,
		onAttr = function(_, attr, fn)
			watchers[attr] = fn
		end,
		bind = function(b, fn)
			taps[b.Name] = fn
		end,
		fit = function() end,
	})
	local gui = into:FindFirstChild("AfkUI")
	local function set(attr, value)
		player:SetAttribute(attr, value)
		if watchers[attr] then
			watchers[attr]()
		end
	end
	local function sync(kind, a, b)
		for _, fn in syncs do
			fn(kind, a, b)
		end
	end
	return { hud = hud, gui = gui, set = set, fired = fired, sync = sync, taps = taps }
end

return function(t)
	t.test("the HUD mirrors the visit's attributes", function()
		local r = rig()
		r.set("AfkElapsed", 125)
		r.set("AfkSpinIn", 0)
		r.set("AfkStay", true)
		local clock = r.gui:FindFirstChild("Clock")
		t.expect(clock.Text == "AFK Island 2:05", `clock says "{clock.Text}"`)
		local spin = r.gui:FindFirstChild("Spin")
		t.expect(spin.Text == "Free spin!", `spin says "{spin.Text}"`)
		local stay = r.gui:FindFirstChild("Stay")
		t.expect(stay.Visible == true, "the nudge shows past the stay mark")
		t.expect(r.gui:FindFirstChild("Back").Text == "Back to Kite Rush", "the way home")
	end)

	t.test("the ladder lights the due chest; the buttons fire intents", function()
		local r = rig()
		r.set("AfkChest", 2)
		local accent = roblox.Color3.fromHex("#ffd43b")
		t.expect(r.gui.Chest2.BackgroundColor3 == accent, "chest 2 is lit")
		t.expect(r.gui.Chest1.BackgroundColor3 ~= accent, "chest 1 is spent/dim")
		r.taps.Chest3()
		t.expect(r.fired[1].name == "AfkChest" and r.fired[1].args[1] == 3, "chest 3 taps")
		r.taps.Spin()
		t.expect(r.fired[2].name == "AfkSpin", "the spin taps")
		r.taps.Stay()
		t.expect(r.fired[3].name == "AfkStay", "the stay taps")
		r.taps.Back()
		t.expect(r.fired[4].name == "AfkBack", "the way home taps")
	end)

	t.test("AfkSync lands the away pay and prizes on the notice line", function()
		local r = rig()
		local notice = r.gui:FindFirstChild("Notice")
		r.sync("away", 14400)
		t.expect(notice.Text == "While you were away: +14.4K Breeze", `away: "{notice.Text}"`)
		r.sync("spin", "Nice", 1000)
		t.expect(notice.Text == "Nice +1.0K Breeze", `spin: "{notice.Text}"`)
	end)
end
