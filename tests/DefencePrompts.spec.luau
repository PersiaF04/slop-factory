-- DefencePrompts (playtest, 12-30): a stray "Interact" prompt from outside showed over the
-- board. While the run's mark is live, prompts off the board are hidden; they come back
-- when it clears, and the board's own prompts are never touched.
local roblox = require("@lune/roblox")
local DefencePrompts = require("../templates/simulator/src/client/DefencePrompts")

local function prompt(parent: any, name: string, enabled: boolean?): any
	local p = roblox.Instance.new("ProximityPrompt")
	p.Name, p.Enabled, p.Parent = name, enabled ~= false, parent
	return p
end

local function rig(attr: string?)
	local root = roblox.Instance.new("Folder")
	local arena = roblox.Instance.new("Model")
	arena.Name, arena.Parent = "DefenceArena", root
	local pad = roblox.Instance.new("Part")
	pad.Parent = arena
	local shop = roblox.Instance.new("Part")
	shop.Parent = root
	local s: any = {
		attr = attr,
		root = root,
		join = prompt(pad, "DefenceJoin"),
		stray = prompt(shop, "Interact"),
		off = prompt(shop, "Closed", false),
	}
	local fns, adds = {}, {}
	s.api = DefencePrompts.new({
		root = root,
		arena = function()
			return arena
		end,
		active = function()
			return s.attr
		end,
		watch = function(fn)
			table.insert(fns, fn)
		end,
		added = function(fn)
			table.insert(adds, fn)
		end,
		defer = function(fn)
			fn()
		end,
	})
	function s.set(v: string?)
		s.attr = v
		for _, fn in fns do
			fn()
		end
	end
	function s.add(p: any)
		for _, fn in adds do
			fn(p)
		end
	end
	return s
end

return function(t)
	t.test("off-board prompts hide while the run is live and come back after", function()
		local s = rig()
		t.expect(s.stray.Enabled, "shown in the hub")
		s.set("defence")
		t.expect(not s.stray.Enabled, "the stray Interact prompt hides on the board")
		t.expect(s.join.Enabled, "the board's own prompt stays")
		local late = prompt(s.root, "Late")
		s.add(late)
		t.expect(not late.Enabled, "a prompt streaming in mid-run hides too")
		s.set(nil)
		t.expect(s.stray.Enabled and late.Enabled, "both come back when the run ends")
		t.expect(not s.off.Enabled, "a prompt that was already off stays off")
	end)

	t.test("another game's session leaves prompts alone; a live run at mount hides", function()
		local s = rig("race")
		t.expect(s.stray.Enabled, "race is not ours")
		local live = rig("defence")
		t.expect(not live.stray.Enabled, "hidden at mount")
		t.expect(live.join.Enabled, "the board's prompt stays at mount")
	end)
end
