--!strict
-- Experience notification budget (engagement rule 15, Roblox's notification rules): at most one
-- notification per player per UTC day, only for an event the game declared as real (a crop is
-- ready, a friend sent a gift), never a nudge. Opting in pays nothing: this module has no reward
-- hook, and tests/Notifications.spec.luau fails any other file that touches
-- ExperienceNotificationService, so every send goes through here. Pure: the caller owns the
-- clock and the send (Open Cloud user notifications).

local Notifications = {}

Notifications.PER_DAY = 1

export type Config = { events: { string } } -- the real game events a notification may announce

local DAY = 86400

function Notifications.new(config: Config)
	local sentDay: { [any]: number } = {}
	local self = {}

	-- Whether a notification for `event` may go to `userId` at `now` (unix seconds). Records the
	-- send when it may, so a second call the same UTC day says no.
	function self.allow(userId: any, event: string, now: number): (boolean, string?)
		if not table.find(config.events, event) then
			return false, `{event} is not a declared game event`
		end
		local day = now // DAY
		if sentDay[userId] == day then
			return false, "already notified today"
		end
		sentDay[userId] = day
		return true, nil
	end

	return self
end

return Notifications
