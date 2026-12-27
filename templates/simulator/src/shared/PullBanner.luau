--!strict
-- PullBanner (#1186): the server-wide rare-pull banner's pure rules. The server's RewardToast
-- (framework RewardFx) already filters to toast-worthy rarities; this keeps the client's queue
-- so banners never overlap: one shows at a time, rarer pulls jump ahead, a burst of the same
-- pull folds into one banner ("x3"), and at most MAX_QUEUE wait, the commonest dropped first.
--
--   local queue = PullBanner.new()
--   PullBanner.push(queue, rarities, event)   -- a RewardToast payload; false when dropped
--   local next = PullBanner.take(queue)       -- the banner to show now, nil when none waits
--   task.delay(PullBanner.hold(rarities, next.rarity), slideOut)
local PullBanner = {}

PullBanner.MAX_QUEUE = 3 -- waiting banners; a Rare burst can't keep a Mythic off screen
PullBanner.MAX_NAME = 32 -- characters kept of a display or critter name from the wire
-- Seconds a banner holds on screen once it lands: longer the rarer, so a Mythic is savoured.
PullBanner.HOLD = table.freeze({ base = 2.4, perRank = 0.8, max = 5 })

-- Player-facing strings, LocalizationService-ready: whole phrases with placeholders.
PullBanner.TEXT = table.freeze({
	pulled = "%s pulled", -- display name
	critter = "%s %s", -- rarity, critter name
	count = "%s x%d", -- the critter line, times pulled in a row
})

-- 1-based rank of `rarity` in the spec's list (rarest last), as framework RewardFx.rank.
local function rankOf(rarities: { { name: string } }, rarity: string?): number?
	for i, tier in rarities do
		if tier.name == rarity then
			return i
		end
	end
	return nil
end

export type Banner = {
	player: string,
	item: string,
	rarity: string,
	id: string?,
	count: number,
	rank: number,
}
export type Queue = { waiting: { Banner } }

function PullBanner.new(): Queue
	return { waiting = {} }
end

-- A non-empty string from the wire, cut to MAX_NAME characters on a UTF-8 boundary.
local function clip(value: any): string?
	if type(value) ~= "string" or value == "" or not utf8.len(value) then
		return nil
	end
	local cut = utf8.offset(value, PullBanner.MAX_NAME + 1)
	return if cut then string.sub(value, 1, cut - 1) else value
end

-- Queues a RewardToast payload. Returns true when it was queued or folded into a waiting
-- banner, false when it is malformed, not toast-worthy, or the queue is full of rarer pulls.
function PullBanner.push(queue: Queue, rarities: { { name: string } }, event: any): boolean
	if type(event) ~= "table" then
		return false
	end
	local who, what, tier = clip(event.player), clip(event.item), clip(event.rarity)
	local found = rankOf(rarities, tier)
	if not who or not what or not tier or not found or found <= 1 then -- RewardFx.isToastWorthy
		return false
	end
	local player, item, rarity, rank =
		who :: string, what :: string, tier :: string, found :: number
	local waiting = queue.waiting
	for _, banner in waiting do
		if banner.player == player and banner.item == item then
			banner.count += 1
			return true
		end
	end
	if #waiting >= PullBanner.MAX_QUEUE then
		if waiting[#waiting].rank >= rank then
			return false -- every waiting banner is at least as rare
		end
		table.remove(waiting) -- the commonest, newest of its rank, is last
	end
	local at = #waiting + 1
	while at > 1 and waiting[at - 1].rank < rank do
		at -= 1
	end
	local id = if type(event.id) == "string" then event.id else nil
	local banner =
		{ player = player, item = item, rarity = rarity, id = id, count = 1, rank = rank }
	table.insert(waiting, at, banner)
	return true
end

-- The next banner to show, removed from the queue; nil when none waits.
function PullBanner.take(queue: Queue): Banner?
	return table.remove(queue.waiting, 1)
end

-- How long `rarity`'s banner holds, in seconds.
function PullBanner.hold(rarities: { { name: string } }, rarity: string): number
	local rank = rankOf(rarities, rarity) or 2
	local h = PullBanner.HOLD
	return math.min(h.max, h.base + (rank - 2) * h.perRank)
end

-- Server: may `who`'s pull of `rank` go out to every client at `now`? The first tier past the
-- commonest goes at most once a HOLD.base per player (an auto-hatching server would flood
-- every client and the queue would drop them anyway); anything rarer always goes. `last`
-- maps who -> the time of their last rank-2 toast; clear a player's entry when they leave.
function PullBanner.allow(last: { [any]: number }, who: any, rank: number, now: number): boolean
	if rank ~= 2 then
		return true
	elseif now - (last[who] or -math.huge) < PullBanner.HOLD.base then
		return false
	end
	last[who] = now
	return true
end

-- The rarest tier of the spec: its banner gets the loud entrance (burst and shine).
function PullBanner.loud(rarities: { { name: string } }, rarity: string): boolean
	return rankOf(rarities, rarity) == #rarities
end

-- The banner's two lines: who pulled, then what ("Legendary Gale Moth x3").
function PullBanner.lines(banner: Banner): (string, string)
	local critter = string.format(PullBanner.TEXT.critter, banner.rarity, banner.item)
	if banner.count > 1 then
		critter = string.format(PullBanner.TEXT.count, critter, banner.count)
	end
	return string.format(PullBanner.TEXT.pulled, banner.player), critter
end

return table.freeze(PullBanner)
