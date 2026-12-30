-- UiSettingsToggles (#1756): five grouped toggles on 44 pt rows — taps send the
-- intent, the Accessibility seam's echo repaints, Lite/reduced gate env.motion.
local Accessibility = require("../packages/framework/src/Accessibility")
local Effects = require("../templates/simulator/src/shared/Effects")
local FakeUi = require("./FakeUi")
local Theme = require("../templates/simulator/src/shared/Theme")
local Toggles = require("../templates/simulator/src/client/ui/SettingsToggles")
local function rig()
	local rbx = FakeUi.world()
	local s = { sent = {}, lite = {}, data = { settings = Accessibility.defaults() } }
	s.live = Accessibility.get(s.data) -- the settings the last sync left live
	s.panel = Toggles.mount({
		rbx = rbx,
		theme = Theme,
		phone = true,
		motion = { press = function() end, setLite = function() end },
		effects = Effects,
		quality = { -- UserGameSettings: high, so Lite comes only from the save
			SavedQualityLevel = { Name = "QualityLevel8" },
			GetPropertyChangedSignal = function()
				return FakeUi.signal()
			end,
		},
		send = function(key: string, value: any)
			table.insert(s.sent, { key = key, value = value })
		end,
		parent = rbx.Instance.new("Frame"),
	})
	function s.answer() -- the sync the server sends back for the last intent
		local i = s.sent[#s.sent]
		local ok = Accessibility.set(s.data, i.key, i.value)
		s.live = Accessibility.get(s.data)
		s.panel.apply(s.live)
		return ok
	end
	return s
end
return function(t)
	t.test("five toggles in three groups on 44 pt rows; the save echo repaints", function()
		local s = rig()
		local names = {
			"Groupsound",
			"Rowmusic",
			"RowsoundEffects",
			"Groupmotion",
			"Rowlite",
			"RowreducedMotion",
			"Groupcontrols",
			"RowinvertY",
		}
		for i, name in names do
			local n = s.panel.root:FindFirstChild(name)
			t.expect(n ~= nil and n.LayoutOrder == i - 1, `missing {name}`)
			t.expect(name:sub(1, 3) ~= "Row" or n.Size.Y.Offset >= 44, `{name} < 44 pt`)
		end
		s.panel.apply(s.live)
		local row = s.panel.root:FindFirstChild("RowreducedMotion")
		row.Activated:Fire()
		t.expect(s.sent[1].key == "reducedMotion" and s.sent[1].value == true)
		t.expect(s.answer() and row.Text == "Reduced motion: On", "the echo is the truth")
		local music = s.panel.root:FindFirstChild("Rowmusic")
		music.Activated:Fire() -- mutes to 0, back on restores the remembered 80
		t.expect(s.sent[2].key == "music" and s.sent[2].value == 0)
		t.expect(s.answer() and music.Text == "Music: Off")
		music.Activated:Fire()
		t.expect(s.answer() and s.sent[3].value == 80 and music.Text == "Music: On")
	end)
end
