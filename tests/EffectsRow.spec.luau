-- The Effects row (#1146): taps send the next level, the synced save is what it shows, and the
-- resolved level drives Motion.setLite, also when the device's graphics setting changes.
local EffectsRow = require("../templates/simulator/src/client/ui/EffectsRow")
local Effects = require("../templates/simulator/src/shared/Effects")
local Theme = require("../templates/simulator/src/shared/Theme")

local function signal()
	local s = { fns = {} }
	function s.Connect(_, fn)
		table.insert(s.fns, fn)
	end
	function s.Fire()
		for _, fn in s.fns do
			fn()
		end
	end
	return s
end

local function rig(quality: string)
	local s = { sent = {}, lite = {}, made = {}, pressed = 0, changed = signal() }
	s.device = { SavedQualityLevel = { Name = quality } }
	function s.device.GetPropertyChangedSignal(_, name)
		return if name == "SavedQualityLevel" then s.changed else nil
	end
	local function new(...)
		return { ... }
	end
	s.row = EffectsRow.mount({
		parent = "card",
		remotes = {
			SetAccessibility = {
				FireServer = function(_, key, value)
					table.insert(s.sent, { key = key, value = value })
				end,
			},
		},
		effects = Effects,
		motion = {
			setLite = function(on)
				table.insert(s.lite, on)
			end,
			press = function()
				s.pressed += 1
			end,
		},
		theme = Theme,
		rbx = {
			Instance = {
				new = function(class)
					local n = { ClassName = class, Activated = signal() }
					table.insert(s.made, n)
					return n
				end,
			},
			Enum = { FontWeight = { Bold = "Bold" } },
			Font = { new = new },
			UDim2 = { new = new },
			Vector2 = { new = new },
		},
		quality = s.device,
	})
	return s
end

return function(t)
	t.test("a 48 px touch row in the card on Theme type, Auto until the first sync", function()
		local s = rig("Automatic")
		local row = s.row.row
		t.expect(row.Parent == "card" and row.Size[4] == 48 and s.pressed == 1, "pressable row")
		t.expect(row.FontFace[1] == Theme.type.label.family, "Theme label face")
		local floor = s.made[2]
		t.expect(floor.ClassName == "UISizeConstraint" and floor.MinSize[2] >= 44, "44 pt floor")
		t.expect(row.Text == "Effects: Auto (Lite)" and s.lite[#s.lite] == true)
	end)

	t.test("a tap sends the next level; only a sync changes what it shows", function()
		local s = rig("QualityLevel8")
		t.expect(s.row.row.Text == "Effects: Auto (Full)" and s.lite[#s.lite] == false)
		s.row.row.Activated.Fire()
		t.expect(s.sent[1].key == "effects" and s.sent[1].value == "full")
		t.expect(s.row.row.Text == "Effects: Auto (Full)", "the server's reply is the truth")
		s.row.apply({ effects = "lite" })
		t.expect(s.row.row.Text == "Effects: Lite" and s.lite[#s.lite] == true, "Lite gates Motion")
		s.row.row.Activated.Fire()
		t.expect(s.sent[2].value == "auto", "Lite cycles back to Auto")
	end)

	t.test("Auto follows the device's graphics setting live; Full ignores it", function()
		local s = rig("QualityLevel8")
		s.device.SavedQualityLevel = { Name = "QualityLevel2" }
		s.changed.Fire()
		t.expect(s.row.row.Text == "Effects: Auto (Lite)" and s.lite[#s.lite] == true)
		s.row.apply({ effects = "full" })
		s.device.SavedQualityLevel = { Name = "QualityLevel1" }
		s.changed.Fire()
		t.expect(s.lite[#s.lite] == false, "an explicit Full ignores the device")
	end)
end
