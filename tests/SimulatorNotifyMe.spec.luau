-- Notify Me (#888): the update board's NotifyMe prompt RSVPs the client to the Experience
-- Event id in workspace.NextUpdateEvent; other prompts pass by, and no id means no call.
local NotifyMe = require("../templates/simulator/src/client/ui/NotifyMe")

local function rig(eventId)
	local fired, rsvps = {}, {}
	NotifyMe.mount({
		prompts = {
			PromptTriggered = {
				Connect = function(_, fn)
					table.insert(fired, fn)
				end,
			},
		},
		social = {
			PromptRSVPToEventAsync = function(_, id)
				table.insert(rsvps, id)
			end,
		},
		eventId = function()
			return eventId
		end,
	})
	return fired[1], rsvps
end

return function(t)
	t.test("a NotifyMe trigger RSVPs the workspace event id", function()
		local trigger, rsvps = rig("evt-42")
		trigger({ Name = "NotifyMe" })
		t.expect(#rsvps == 1 and rsvps[1] == "evt-42", `rsvps: {#rsvps}`)
	end)

	t.test("other prompts pass by and a missing event id RSVPs nothing", function()
		local trigger, rsvps = rig("evt-42")
		trigger({ Name = "FuseMachine" })
		trigger({ Name = "EnchantAltar" })
		t.expect(#rsvps == 0, "other prompts ignored")
		local trigger2, rsvps2 = rig(nil)
		trigger2({ Name = "NotifyMe" })
		t.expect(#rsvps2 == 0, "no event id: no RSVP call")
	end)
end
