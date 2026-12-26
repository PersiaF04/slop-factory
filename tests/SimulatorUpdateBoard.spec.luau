-- Next-update board (#888): the sign counts down to event.starts, shows LIVE through ends,
-- idles between events, and its Notify Me prompt is enabled only when spec event.notifyId
-- names a Roblox event.
local rbx = require("@lune/roblox")
local UpdateBoard = require("../templates/simulator/src/server/UpdateBoard")
local Rules = require("../templates/simulator/src/shared/Rules")

local palette = { ground = { 60, 60, 70 }, accent = { 255, 200, 60 } }
local STARTS, ENDS = 1_800_000_000, 1_800_100_000

local function board(notifyId)
	return UpdateBoard.start({
		rbx = rbx,
		rules = Rules,
		config = {
			event = { name = "Sky Fest", starts = STARTS, ends = ENDS, notifyId = notifyId },
		},
		palette = palette,
	})
end

return function(t)
	t.test("the banner counts down to starts, is LIVE through ends, and idles after", function()
		local config = { event = { name = "Sky Fest", starts = STARTS, ends = ENDS } }
		t.expect(
			Rules.updateBanner(config, STARTS - 90000) == "Sky Fest in 1d 01:00",
			Rules.updateBanner(config, STARTS - 90000)
		)
		t.expect(Rules.updateBanner(config, STARTS + 60) == "Sky Fest — LIVE")
		t.expect(Rules.updateBanner(config, ENDS + 60) == Rules.UPDATE_TEXT.idle)
		t.expect(Rules.updateBanner({}, 0) == Rules.UPDATE_TEXT.idle, "no event, no countdown")
	end)

	t.test("refresh paints the banner; Notify Me waits on spec event.notifyId", function()
		local quiet = board(nil)
		quiet.refresh(STARTS - 3600)
		t.expect(quiet.line.Text == "Sky Fest in 0d 01:00", quiet.line.Text)
		t.expect(quiet.prompt.Enabled == false, "no notifyId: prompt stays off")
		local wired = board("evt-42")
		t.expect(wired.prompt.Enabled == true, "notifyId set: prompt offers RSVP")
		t.expect(wired.prompt.Name == "UpdateRsvp", "the client hooks this prompt name")
	end)
end
