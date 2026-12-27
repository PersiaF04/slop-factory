--!strict
-- FriendParty (#1212): the friends-in-server boost chip's pure rules. The server counts the
-- friends it pays for (Social, the "Friends" attribute); the chip only spells that count as
-- the % bonus, marks a Roblox party (Player.PartyId) sharing this server, and offers the
-- SocialService invite. Display only: the chip never decides a reward.
--
--   local view = FriendParty.view(Config.social.friendBonus, player:GetAttribute("Friends"))
--   label.Text = view.text                        -- "+20% 2/3"
--   local mates = FriendParty.partySize(player.PartyId, ids) -- others here in my party

local FriendParty = {}

-- Every player-facing line, one table so it can be translated (#156).
FriendParty.TEXT = table.freeze({
	chip = "+%d%% %d/%d", -- the live bonus and friends counted out of the cap
	party = "x%d", -- party members in this server, beside the pennant
	invite = "Invite", -- the invite button's accessible name
})

export type Spec = { perFriend: number, maxFriends: number }
export type View = { count: number, pct: number, max: number, full: boolean, text: string }

-- The chip for the server's friend count: counted friends stop at the cap, the % is what the
-- server's FriendBonus pays (perFriend * counted), rounded to a whole percent.
function FriendParty.view(spec: Spec, friends: any): View
	local raw = if type(friends) == "number" and friends == friends then friends else 0
	local count = math.clamp(math.floor(raw), 0, spec.maxFriends)
	local pct = math.floor(count * spec.perFriend * 100 + 0.5)
	return table.freeze({
		count = count,
		pct = pct,
		max = spec.maxFriends,
		full = count >= spec.maxFriends,
		text = string.format(FriendParty.TEXT.chip, pct, count, spec.maxFriends),
	})
end

-- How many OTHER players here share my Roblox party: 0 when I'm in none ("" or nil PartyId).
-- `others` are the PartyIds of everyone else in the server.
function FriendParty.partySize(mine: any, others: { any }): number
	if type(mine) ~= "string" or mine == "" then
		return 0
	end
	local n = 0
	for _, id in others do
		if id == mine then
			n += 1
		end
	end
	return n
end

-- "up" when a friend joined (celebrate), "down" when one left (a quiet settle), nil when the
-- counted friends didn't move (a join past the cap changes nothing on the chip).
function FriendParty.change(before: View?, after: View): string?
	local was = if before then before.count else after.count
	if was == after.count then
		return nil
	end
	return if after.count > was then "up" else "down"
end

return table.freeze(FriendParty)
