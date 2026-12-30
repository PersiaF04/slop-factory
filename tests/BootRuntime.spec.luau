-- Boot harness, part 2 (#1756): loops run bounded frames, deferred work runs, events connect and
-- fire, and an error in any thread or handler is kept with its traceback, never lost.
local Loader = require("./boot/Loader")
local Scheduler = require("./boot/Scheduler")
local Signals = require("./boot/Signals")

local SOURCE = [[
local Lib = require(game:GetService("ReplicatedStorage").Lib)
local log = Lib.log
task.spawn(function()
	while true do
		log.frames = (log.frames or 0) + 1
		task.wait()
	end
end)
task.defer(function()
	table.insert(log, "deferred")
end)
task.wait(1) -- the boot thread does not stop here
table.insert(log, "booted")
local button = Instance.new("TextButton")
button.Activated:Connect(function(n)
	table.insert(log, `pressed {n}`)
	error("handler broke")
end)
button:GetAttributeChangedSignal("Coins"):Once(function()
	table.insert(log, "coins")
end)
log.button = button
]]

return function(t)
	t.test("loops run bounded frames, deferred work runs, handler errors are kept", function()
		local scheduler = Scheduler.new()
		local boot = Loader.new("tests/fixtures/boot/default.project.json", scheduler.globals)
		Signals.install(scheduler.task.spawn)
		local script = boot.env.Instance.new("LocalScript")
		script.Source, script.Parent = SOURCE, boot.game:GetService("StarterPlayer")
		scheduler.run(boot.load(script))
		local log = boot.require(boot.game:GetService("ReplicatedStorage").Lib).log
		t.expect(log[1] == "booted" and log[2] == "deferred", table.concat(log, ","))
		t.expect(log.frames == Scheduler.FRAMES + 1, `the loop ran {log.frames} frames`)
		t.expect(coroutine.status(scheduler.boot) == "dead" and #scheduler.errors == 0)
		Signals.get(log.button, "Activated"):Fire(3)
		Signals.get(log.button, "attr.Coins"):Fire()
		t.expect(log[3] == "pressed 3" and log[4] == "coins", table.concat(log, ","))
		local err = scheduler.errors[1]
		t.expect(#scheduler.errors == 1 and string.find(err, "handler broke", 1, true) ~= nil)
	end)
end
