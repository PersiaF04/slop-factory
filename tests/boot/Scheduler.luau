-- Boot harness, part 2 (#1756): Roblox's `task`. The boot thread never waits; another thread's
-- wait resumes in the next of FRAMES rounds, so `while true do task.wait() end` ends. Deferred
-- and delayed work runs in the next round. An error in any thread lands in `errors`.
local Scheduler = {}
Scheduler.FRAMES = 60

function Scheduler.new()
	local self = { errors = {} :: { string }, boot = nil :: thread? }
	local queue, spins = {}, 0
	local function step(co: thread, ...: any)
		local ok, err = coroutine.resume(co, ...)
		if not ok then
			table.insert(self.errors, debug.traceback(co, tostring(err)))
		end
	end
	local function later(fn: any, ...: any): thread
		local co = if type(fn) == "thread" then fn else coroutine.create(fn)
		table.insert(queue, { co, table.pack(...) })
		return co
	end
	local function wait(): number
		if coroutine.running() == self.boot then
			spins += 1
			assert(spins < 500, "the boot thread waits in a loop")
			return 0
		end
		later(coroutine.running(), 1 / 60)
		return coroutine.yield()
	end
	local function spawn(fn: any, ...: any): thread
		local co = if type(fn) == "thread" then fn else coroutine.create(fn)
		step(co, ...)
		return co
	end
	local function delay(_: number?, fn: any, ...: any): thread
		return later(fn, ...)
	end
	local noop = function() end
	self.task = { spawn = spawn, defer = later, delay = delay, wait = wait, cancel = noop }
	self.task.synchronize, self.task.desynchronize = noop, noop
	self.globals = { task = self.task, wait = wait, spawn = spawn, delay = delay, tick = os.clock }

	-- Runs `fn` as the boot thread, then FRAMES rounds of the work it queued.
	function self.run(fn: () -> ())
		self.boot = coroutine.create(fn)
		step(self.boot)
		self.flush()
	end
	function self.flush()
		for _ = 1, Scheduler.FRAMES do
			local batch = queue
			queue = {}
			for _, job in batch do
				if coroutine.status(job[1]) == "suspended" then
					step(job[1], table.unpack(job[2], 1, job[2].n))
				end
			end
		end
	end
	return self
end

return Scheduler
