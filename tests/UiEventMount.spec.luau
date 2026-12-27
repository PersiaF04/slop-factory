-- EventMount (#1145): a weekend event dresses the HUD's base accent and kraft surfaces from
-- outside (a fake dress over real lune instances), wears the event's tokens only while it runs,
-- and words the ribbon toast with an honest countdown in the event hue.
local roblox = require("@lune/roblox")
local EventLook = require("../templates/simulator/src/shared/EventLook")
local EventMount = require("../templates/simulator/src/client/ui/EventMount")
local Theme = require("../templates/simulator/src/shared/Theme")

local STARTS, ENDS = 1000000, 1000000 + 3 * 86400
local CONFIG = { event = { starts = STARTS, ends = ENDS } }
local RULES = { -- the server's window, as shared/Rules.event answers it
	event = function(config: any, now: number): (boolean, number)
		local on = now >= config.event.starts and now < config.event.ends
		return on, if on then config.event.ends - now else 0
	end,
}

local function rig()
	local root = roblox.Instance.new("Frame")
	local function frame(class: string, hex: string, text: string?): any
		local g = roblox.Instance.new(class)
		g.Name = `{class}{#root:GetChildren()}` -- lune hands out fresh wrappers: key by name
		g.BackgroundColor3, g.Parent = roblox.Color3.fromHex(hex), root
		g[if text then "TextColor3" else "Name"] = if text
			then roblox.Color3.fromHex(text)
			else g.Name
		return g
	end
	local log = { added = {}, worn = {} } -- added: what the scan dressed, by element name
	local dress = {
		add = function(g: any, property: string, role: string)
			log.added[g.Name] = log.added[g.Name] or {}
			log.added[g.Name][property] = role
		end,
		has = function(g: any): boolean
			return log.added[g.Name] ~= nil
		end,
		wear = function(tokens: any)
			table.insert(log.worn, tokens)
		end,
	}
	local o = { dress = dress, look = EventLook, config = CONFIG, rules = RULES, theme = Theme }
	o.Color3, o.name = roblox.Color3, "Iron Tempest"
	function o.roots()
		return { root }
	end
	local mount = EventMount.mount(o)
	return mount, frame, log
end

return function(t)
	t.test("off, then soon: the HUD stays base, the ribbon counts down to the start", function()
		local mount, frame, log = rig()
		local band = frame("Frame", Theme.base.accent)
		t.expect(mount.tick(STARTS - 30 * 86400) == nil, "nothing to show a month out")
		local text, hue = mount.tick(STARTS - (2 * 86400 + 4 * 3600 + 59))
		t.expect(text == "Iron Tempest is coming\nStarts in 2d 04h", tostring(text))
		t.expect(hue == Theme.base.accent and log.worn[2] == Theme.base, "base")
		t.expect(not log.added[band.Name], "nothing dressed outside the event")
	end)

	t.test("on: base surfaces are dressed and the event worn, rescans only now and then", function()
		local mount, frame, log = rig()
		local onText = Theme.textOn(Theme.base, "accent")
		local band = frame("TextLabel", Theme.base.accent, onText)
		local tail = frame("Frame", Theme.base.kraft)
		local other = frame("Frame", Theme.base.paper)
		local at = ENDS - (5 * 3600 + 7 * 60 + 30)
		local text, hue = mount.tick(at)
		local event = EventLook.tokens(CONFIG)
		t.expect(text == "Iron Tempest is on!\nEnds in 5h 07m", tostring(text))
		t.expect(hue == event.accent and log.worn[1].accent == event.accent, "the event hue")
		t.expect(
			log.added[band.Name].BackgroundColor3 == "accent" and log.added[band.Name].TextColor3
		)
		t.expect(log.added[tail.Name].BackgroundColor3 == "kraft" and not log.added[other.Name])
		local late = frame("Frame", Theme.base.accent) -- built during the event
		mount.tick(at + EventMount.RESCAN - 1)
		t.expect(not log.added[late.Name], "no rescan within RESCAN seconds")
		mount.tick(at + EventMount.RESCAN)
		t.expect(log.added[late.Name] ~= nil, "a new surface takes the event")
		mount.tick(ENDS)
		t.expect(log.worn[#log.worn] == Theme.base, "the end fades it all back")
	end)
end
