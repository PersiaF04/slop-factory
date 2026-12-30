-- Boot harness (#1756): a template's place with the whole harness installed, and its boots.
local Client = require("./Client")
local Instances = require("./Instances")
local Loader = require("./Loader")
local Scheduler = require("./Scheduler")
local Services = require("./Services")
local Signals = require("./Signals")

local Boot = {}

function Boot.new(project: string): (any, any)
	local scheduler = Scheduler.new()
	for key, value in Instances.globals do
		scheduler.globals[key] = value
	end
	scheduler.globals.UserSettings = Client.UserSettings
	local loader = Loader.new(project, scheduler.globals)
	loader.fixes = Client.FIXES
	Signals.reset() -- the last boot's signals held its whole place
	Signals.install(scheduler.task.spawn)
	Instances.install()
	Services.install()
	Client.install()
	return loader, scheduler
end

-- Runs the place's server script, then a player joins and the work it queued runs.
function Boot.server(project: string): (any, any, any)
	local loader, scheduler = Boot.new(project)
	Services.world(loader.game, "server")
	local server = loader.game:GetService("ServerScriptService"):FindFirstChildWhichIsA("Script")
	scheduler.run(loader.load(server))
	local player = Services.join(loader.game)
	scheduler.flush()
	return loader, scheduler, player
end

-- The server boot, then the joined player's client on `device` (a phone by default) against
-- the remotes and leaderstats that server made.
function Boot.client(project: string, device: any?): (any, any)
	local loader, scheduler = Boot.server(project)
	Client.device(loader.game, device or Client.PHONE)
	Services.world(loader.game, "client")
	local client =
		loader.game:GetService("StarterPlayer"):FindFirstChildWhichIsA("LocalScript", true)
	scheduler.run(loader.load(client))
	return loader, scheduler
end

return Boot
