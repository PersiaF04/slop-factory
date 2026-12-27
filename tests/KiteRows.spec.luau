-- The kite rows (#1170): two 48 px touch rows in the Settings card; a tap sends the next view,
-- and only the synced save changes what they show.
local KiteRows = require("../templates/simulator/src/client/ui/KiteRows")
local KiteView = require("../templates/simulator/src/shared/KiteView")
local Theme = require("../templates/simulator/src/shared/Theme")
local F = require("./KiteFakes")

local function rig()
	local s = { sent = {}, made = {}, pressed = 0 }
	local function new(...)
		return { ... }
	end
	s.ui = KiteRows.mount({
		parent = "card",
		remotes = {
			SetAccessibility = {
				FireServer = function(_, key, value)
					table.insert(s.sent, { key = key, value = value })
				end,
			},
		},
		view = KiteView,
		motion = {
			press = function()
				s.pressed += 1
			end,
		},
		theme = Theme,
		rbx = {
			Instance = {
				new = function(class)
					local n = { ClassName = class, Activated = F.signal() }
					table.insert(s.made, n)
					return n
				end,
			},
			Enum = { FontWeight = { Bold = "Bold" } },
			Font = { new = new },
			UDim2 = { new = new },
			Vector2 = { new = new },
		},
	})
	return s
end

return function(t)
	t.test(
		-- Three rows since 12-27: Critters joined the kites (Persia: "what happened to the
		-- kite and critter hiding thing").
		"three pressable 48 px rows in the card, 44 pt floors, Show until the first sync",
		function()
			local s = rig()
			local others, mine = s.ui.rows.otherKites, s.ui.rows.myKite
			t.expect(others.Parent == "card" and mine.Parent == "card" and s.pressed == 3)
			t.expect(others.Size[4] == 48 and others.FontFace[1] == Theme.type.label.family)
			t.expect(s.made[2].ClassName == "UISizeConstraint" and s.made[2].MinSize[2] >= 44)
			t.expect(others.Text == "Other kites: Show" and mine.Text == "My kite: Show")
			t.expect(s.ui.rows.critters.Text == "Critters: Show")
		end
	)

	t.test("a tap sends the next view; only a sync changes the text", function()
		local s = rig()
		s.ui.rows.otherKites.Activated:Fire()
		t.expect(s.sent[1].key == "otherKites" and s.sent[1].value == "faded")
		t.expect(
			s.ui.rows.otherKites.Text == "Other kites: Show",
			"the server's reply is the truth"
		)
		s.ui.apply({ otherKites = "hide", myKite = "faded", critters = "hide" })
		t.expect(s.ui.rows.critters.Text == "Critters: Hide")
		t.expect(s.ui.rows.otherKites.Text == "Other kites: Hide")
		t.expect(s.ui.rows.myKite.Text == "My kite: Faded")
		s.ui.rows.otherKites.Activated:Fire()
		s.ui.rows.myKite.Activated:Fire()
		t.expect(
			-- My kite cycles Show / Faded / Hide since 12-27: after Faded comes Hide.
			s.sent[2].value == "show"
				and s.sent[3].key == "myKite"
				and s.sent[3].value == "hide"
		)
	end)
end
