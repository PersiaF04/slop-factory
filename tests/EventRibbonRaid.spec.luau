-- The event ribbon under the raid toast (#1562, Devin review of #1622 and #1625): the Tempest
-- event and its raid start together on the hour, and the raid's countdown outranks the event,
-- so the ribbon's EVENT_RIBBON seconds count only while it is the top toast, the one that reads.
local fs = require("@lune/fs")
local Rules = require("../templates/simulator/src/shared/Rules")
local ToastStack = require("../templates/simulator/src/shared/ToastStack")

local ORDER = { "reveal", "raid", "event" }

-- One tick a second, as the HUD's event loop runs: the ribbon is on top unless `raidUntil`.
local function run(seconds: number, raidUntil: number): { boolean }
	local stack, clock, shown = ToastStack.new(ORDER), nil, {}
	for now = 0, seconds - 1 do
		local show
		clock, show = Rules.ribbonClock(clock, "truetrue", now, ToastStack.top(stack) == "event")
		ToastStack.post(stack, "event", if show then `Tempest {now}` else nil)
		ToastStack.post(stack, "raid", if now < raidUntil then `Raid {now}` else nil)
		shown[now] = show and ToastStack.top(stack) == "event" -- read by the player this second
	end
	return shown
end

local function count(shown: { boolean }): number
	local n = 0
	for _, on in shown do
		n += if on then 1 else 0
	end
	return n
end

return function(t)
	t.test("the top toast is the first visible kind, nil when none", function()
		local stack = ToastStack.new(ORDER)
		t.expect(ToastStack.top(stack) == nil, "empty")
		ToastStack.post(stack, "event", "Tempest")
		ToastStack.post(stack, "raid", "Raid 3:00")
		t.expect(ToastStack.top(stack) == "raid", "the raid outranks the event")
		ToastStack.dismiss(stack, "raid")
		t.expect(ToastStack.top(stack) == "event", "a dismissed raid lets the event read")
	end)

	t.test("alone, the ribbon reads for EVENT_RIBBON seconds and hides for good", function()
		local shown = run(60, 0)
		t.expect(count(shown) == Rules.EVENT_RIBBON, `read {count(shown)} s`)
		t.expect(not shown[Rules.EVENT_RIBBON] and not shown[59], "no repost on countdown ticks")
	end)

	t.test("a three-minute raid at the launch holds the ribbon until it clears", function()
		local shown = run(240, 180)
		t.expect(not shown[0] and not shown[179], "under the raid it does not read")
		t.expect(shown[180], "it reads once the raid clears")
		t.expect(count(shown) == Rules.EVENT_RIBBON, `read {count(shown)} s in all`)
	end)

	t.test("a new key restarts the clock", function()
		local clock = Rules.ribbonClock(nil, "truetrue", 0, true)
		clock = Rules.ribbonClock(clock, "truetrue", 20, true)
		local _, show = Rules.ribbonClock(clock, "falsetrue", 21, true)
		t.expect(show, "the event's next phase shows its ribbon again")
	end)

	t.test("a dismissed preview never hides the launch ribbon (Devin, Codex on #1673)", function()
		local stack, clock, read = ToastStack.new(ORDER), nil, 0
		for now = 0, 300 do
			local key = if now < 60 then "truefalse" else "truetrue" -- the preview, then launch
			local show, fresh
			clock, show, fresh =
				Rules.ribbonClock(clock, key, now, ToastStack.top(stack) == "event")
			if fresh then
				ToastStack.post(stack, "event", nil) -- as the HUD does on a new key
			end
			ToastStack.post(stack, "event", if show then `Tempest {now}` else nil)
			ToastStack.post(stack, "raid", if now >= 60 and now < 240 then `Raid {now}` else nil)
			if now == 2 then
				t.expect(ToastStack.dismiss(stack, "event"), "the player taps the preview away")
			end
			if now >= 240 and show and ToastStack.top(stack) == "event" then
				read += 1
			end
		end
		t.expect(read == Rules.EVENT_RIBBON, `the launch ribbon read {read} s after the raid`)
	end)

	t.test("the HUD times the ribbon by the toast stack's top", function()
		local init = fs.readFile("templates/simulator/src/client/init.client.luau")
		t.expect(init:find("env.toastTop = toasts.top", 1, true) ~= nil, "toasts expose the top")
		t.expect(init:find('env.toastTop() == "event"', 1, true) ~= nil, "the clock reads it")
		t.expect(init:find("ribbonUntil", 1, true) == nil, "no wall-clock ribbon timer")
		t.expect(
			init:find("if freshRibbon then", 1, true) ~= nil,
			"a new phase clears the old toast"
		)
	end)
end
