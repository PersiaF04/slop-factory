--!strict
-- One save API for every template, on ProfileStore's session-locked profiles.
-- ProfileStore is injected (server code requires the vendored module) so this stays testable.
-- ProfileStore itself ends every session on shutdown (BindToClose).

local SaveSchema = require("./SaveSchema")

export type Options = {
	profileStore: any,
	storeName: string,
	schema: SaveSchema.SaveSchema,
	wait: ((seconds: number) -> number)?, -- task.wait by default
}

local Saves = {}

function Saves.new(options: Options)
	local store = options.profileStore.New(options.storeName, options.schema:fresh())
	local profiles: { [any]: any } = {}
	local self = {}

	local function inGame(player: any): boolean
		return player.Parent ~= nil
	end

	-- Starts the player's session and returns their migrated data, or kicks and returns nil.
	-- Call from PlayerAdded on the server.
	function self.load(player: any): SaveSchema.Data?
		local profile = store:StartSessionAsync(`Player_{player.UserId}`, {
			Cancel = function()
				return not inGame(player)
			end,
		})
		if not profile then
			if inGame(player) then
				player:Kick("Could not load your save. Please rejoin.")
			end
			return nil
		end
		local data, reason = options.schema:load(profile.Data)
		if not data then
			profile:EndSession()
			player:Kick(reason)
			return nil
		end
		profile.Data = data
		profile:AddUserId(player.UserId)
		profile.OnSessionEnd:Connect(function()
			-- Not released by us: another server took the session.
			if profiles[player] == profile then
				profiles[player] = nil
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
	-- or `timeout` seconds pass. Also succeeds if the player leaves and the final save has it.
	function self.awaitSaved(player: any, check: (saved: any) -> boolean, timeout: number?): boolean
		local profile = profiles[player]
		if not profile then
			return false
		end
		local sleep = options.wait or (task :: any).wait
		local remaining = timeout or 30
		profile:Save()
		while not check(profile.LastSavedData) do
			if remaining <= 0 then
				return false
			end
			remaining -= sleep(0.5)
		end
		return true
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
