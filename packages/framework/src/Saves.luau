--!strict
-- One save API for every template, on ProfileStore's session-locked profiles.
-- ProfileStore is injected (server code requires the vendored module) so this stays testable.
-- ProfileStore itself ends every session on shutdown (BindToClose). What happens on a
-- DataStore outage, a teleport or a double join: docs/saves.md.

local SaveSchema = require("./SaveSchema")

export type Options = {
	profileStore: any,
	storeName: string,
	schema: SaveSchema.SaveSchema,
	wait: ((seconds: number) -> number)?, -- task.wait by default
	warn: ((message: string) -> ())?, -- warn by default
}

local Saves = {}

-- The profile key for a player: built from the UserId alone, so a right-to-erasure request
-- (which names only the UserId) finds the save to delete.
function Saves.key(userId: number): string
	return `Player_{userId}`
end

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, inner in value do
		copy[key] = deepCopy(inner)
	end
	return copy
end

function Saves.new(options: Options)
	local store = options.profileStore.New(options.storeName, options.schema:fresh())
	local profiles: { [any]: any } = {}
	-- Sessions another server took: their LastSavedData is that server's save, not ours.
	local taken: { [any]: boolean } = setmetatable({}, { __mode = "k" }) :: any
	local self = {}

	local function inGame(player: any): boolean
		return player.Parent ~= nil
	end

	-- Starts the player's session and returns their migrated data, or kicks and returns nil.
	-- Call from PlayerAdded on the server. Every kick is announced on the audit log first.
	function self.load(player: any): SaveSchema.Data?
		local log: (message: string) -> () = options.warn or warn
		local profile = store:StartSessionAsync(Saves.key(player.UserId), {
			Cancel = function()
				return not inGame(player)
			end,
		})
		if not profile then
			if inGame(player) then
				log(`save {Saves.key(player.UserId)} never opened: kicking`)
				player:Kick("Could not load your save. Please rejoin.")
			end
			return nil
		end
		-- Migrate a copy: a migration that throws leaves the stored save exactly as it was.
		local ok, data, reason = pcall(options.schema.load, options.schema, deepCopy(profile.Data))
		if not ok or not data then
			profile:EndSession()
			log(
				`save {Saves.key(player.UserId)} failed to load: {if ok then reason else data}: kicking`
			)
			player:Kick(if ok then reason else "Could not load your save. Please rejoin.")
			return nil
		end
		profile.Data = data
		profile:AddUserId(player.UserId)
		profile.OnSessionEnd:Connect(function()
			if profiles[player] ~= profile then
				return -- released by us
			end
			profiles[player] = nil
			-- On shutdown ProfileStore ends every session itself; Roblox tells the player.
			if not options.profileStore.IsClosing then
				taken[profile] = true
				log(`save {Saves.key(player.UserId)} opened on another server: kicking`)
				player:Kick("Your save was opened on another server. Please rejoin.")
			end
		end)
		if not inGame(player) then
			profile:EndSession()
			return nil
		end
		profiles[player] = profile
		return data
	end

	-- The player's live data, or nil if they have no active session.
	function self.get(player: any): SaveSchema.Data?
		local profile = profiles[player]
		return if profile then profile.Data else nil
	end

	-- Saves now and yields until the persisted copy passes `check` (e.g. holds a purchase id),
	-- or `timeout` seconds pass. Also succeeds if the player leaves and the final save has it;
	-- fails at once if another server takes the session.
	function self.awaitSaved(player: any, check: (saved: any) -> boolean, timeout: number?): boolean
		local profile = profiles[player]
		if not profile then
			return false
		end
		local sleep = options.wait or (task :: any).wait
		local remaining = timeout or 30
		profile:Save()
		while not check(profile.LastSavedData) do
			if remaining <= 0 or taken[profile] then
				return false
			end
			remaining -= sleep(0.5)
		end
		return not taken[profile]
	end

	-- Saves and ends the session. Call from PlayerRemoving.
	function self.release(player: any)
		local profile = profiles[player]
		profiles[player] = nil
		if profile then
			profile:EndSession()
		end
	end

	return self
end

return Saves
