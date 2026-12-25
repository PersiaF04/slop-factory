local StealShield = require("../packages/framework/src/StealShield")
local Visits = require("../packages/framework/src/Visits")

return function(t)
	t.test("visits follow the host's setting", function()
		local settings = { host = "friends" }
		local visits = Visits.new({
			settingOf = function(host)
				return settings[host]
			end,
			isFriends = function(a, b)
				return (a == "pal" and b == "host") or (a == "host" and b == "pal")
			end,
			spawnOf = function(host)
				return if host == "host" or host == "open" then `{host}-spawn` else nil
			end,
		})
		t.expect(visits.request("pal", "host") == "host-spawn", "friends may visit")
		t.expect(select(2, visits.request("stranger", "host")) == "base closed to visitors")
		settings.host = "everyone"
		t.expect(visits.request("stranger", "host") == "host-spawn")
		settings.host = "nobody"
		t.expect(visits.request("pal", "host") == nil, "nobody means nobody")
		t.expect(select(2, visits.request("host", "host")) == "that's your base")
		t.expect(visits.request("stranger", "open") == nil, "unset setting defaults to friends")
		settings.lone = "everyone"
		t.expect(select(2, visits.request("pal", "lone")) == "no base yet")
	end)

	t.test("a robbed base is protected for the window, then open again", function()
		local shield = StealShield.new({ seconds = 30 })
		t.expect(not shield.protected("v", 0) and shield.remaining("v", 0) == 0)
		shield.stolen("v", 100)
		t.expect(shield.protected("v", 100) and shield.protected("v", 129.9))
		t.expect(shield.remaining("v", 110) == 20)
		t.expect(not shield.protected("v", 130), "window ends")
		t.expect(not shield.protected("other", 110), "only the victim is shielded")
		shield.stolen("v", 200)
		shield.forget("v")
		t.expect(not shield.protected("v", 201), "forgotten on leave")
		t.expect(not pcall(StealShield.new, { seconds = -1 }))
	end)
end
