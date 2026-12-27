--!strict
-- Retention goals (#1564): D1/D7 targets, 12 playtime gift rows, and live on-screen summaries
-- for all four retention hooks (playtime gifts, daily spin, daily streak, quests). Display only.
local Rules = require("./Rules")

local RetentionGoals = {}
local fmt = string.format

RetentionGoals.TARGETS =
	table.freeze({ d1 = 0.13, d7 = 0.03, sessionMinutes = 12, sessionsPerDay = 2 })
RetentionGoals.TEXT = table.freeze({
	giftsTitle = "Playtime Gifts",
	giftReady = "Gift ready!",
	giftWait = "Gift %s",
	giftDone = "Gifts %d/%d",
	spinReady = "Spin ready!",
	spinWait = "Spin %s",
	spinDone = "Spins done",
	streakReady = "Day %d claim!",
	streakWait = "Day %d/%d",
	questsReady = "%d quest ready!",
	questsWait = "Quests %d/%d",
	claimed = "Claimed",
	claim = "Claim",
	minute = "%dm",
	trainsName = "Trains",
	spinName = "Spin",
	spinsName = "Spins",
	petName = "Critter",
	boostFor = "%s %d min",
	trains = "+%s trains",
	currency = "+%s %s",
	boost = "%dm %s x2",
	spin = "+%d spin",
	pet = "Exclusive!",
})

export type GiftRow = {
	slot: number,
	at: number,
	text: string,
	state: string,
	left: number,
	big: string, -- the card's headline ("+100", "2x")
	small: string, -- what it is ("Trains", "Breeze 5 min")
}
export type GoalItem = { id: string, text: string, ready: boolean, count: number, panel: string }

function RetentionGoals.clock(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	if s >= 3600 then
		return fmt("%d:%02d:%02d", s // 3600, s // 60 % 60, s % 60)
	end
	return fmt("%d:%02d", s // 60, s % 60)
end

function RetentionGoals.rewardText(reward: any, abbr: (number) -> string): string
	local t = RetentionGoals.TEXT
	if reward.trains then
		return fmt(t.trains, abbr(reward.trains))
	elseif reward.currency then
		return fmt(t.currency, abbr(reward.amount or 0), reward.currency)
	elseif reward.boost then
		return fmt(t.boost, reward.minutes or 0, reward.boost)
	elseif reward.spin then
		return fmt(t.spin, reward.spin)
	end
	return t.pet
end

-- A gift card's two lines: the amount big, what it is small (Persia, 12-27: the shelf "needs
-- better formatting" than three lines of small text).
function RetentionGoals.rewardParts(reward: any, abbr: (number) -> string): (string, string)
	local t = RetentionGoals.TEXT
	if reward.trains then
		return `+{abbr(reward.trains)}`, t.trainsName
	elseif reward.currency then
		return `+{abbr(reward.amount or 0)}`, reward.currency
	elseif reward.boost then
		local name = string.upper(string.sub(reward.boost, 1, 1)) .. string.sub(reward.boost, 2)
		return "2x", fmt(t.boostFor, name, reward.minutes or 0)
	elseif reward.spin then
		return `+{reward.spin}`, if reward.spin == 1 then t.spinName else t.spinsName
	end
	return t.pet, t.petName
end

function RetentionGoals.giftRows(
	config: any,
	session: any?,
	now: number,
	abbr: (number) -> string
): { GiftRow }
	local started = if session and type(session.started) == "number" then session.started else now
	local done: { [number]: boolean } = {}
	if session and type(session.claimed) == "table" then
		for key, value in session.claimed do
			if type(value) == "number" then
				done[value] = true
			elseif value == true and type(key) == "number" then
				done[key] = true
			end
		end
	end
	local out: { GiftRow } = {}
	for slot, gift in Rules.gifts(config) do
		local left = math.max(0, started + gift.at * 60 - now)
		local state = if done[slot] then "claimed" elseif left <= 0 then "ready" else "locked"
		local text = RetentionGoals.rewardText(gift.reward, abbr)
		local big, small = RetentionGoals.rewardParts(gift.reward, abbr)
		local row = { slot = slot, at = gift.at, text = text, state = state, left = left }
		row.big, row.small = big, small
		table.insert(out, row :: any)
	end
	return out
end

local function item(
	id: string,
	text: string,
	ready: boolean,
	count: number,
	panel: string
): GoalItem
	return { id = id, text = text, ready = ready, count = count, panel = panel }
end

function RetentionGoals.summary(config: any, state: any, now: number): { GoalItem }
	local t, gifts = RetentionGoals.TEXT, Rules.gifts(config)
	local readyG, nextLeft, claimed = 0, math.huge, 0
	for _, row in RetentionGoals.giftRows(config, state.gifts, now, Rules.abbreviate) do
		if row.state == "ready" then
			readyG += 1
		elseif row.state == "claimed" then
			claimed += 1
		elseif row.left < nextLeft then
			nextLeft = row.left
		end
	end
	local gTxt = if readyG > 0
		then t.giftReady
		elseif nextLeft < math.huge then fmt(t.giftWait, RetentionGoals.clock(nextLeft))
		else fmt(t.giftDone, claimed, #gifts)
	local sLeft = state.spinLeft
	local sReady = sLeft == 0
	local sTxt = if sReady
		then t.spinReady
		elseif type(sLeft) == "number" and sLeft > 0 then fmt(
			t.spinWait,
			RetentionGoals.clock(sLeft)
		)
		else t.spinDone
	local st = state.streak or {}
	local rewards = config.liveops and config.liveops.streak and config.liveops.streak.rewards
	local days = math.max(1, if rewards then #rewards else 0)
	local day = math.max(1, st.day or 1)
	local stReady = st.ready == true
	local stTxt = if stReady
		then fmt(t.streakReady, day)
		else fmt(t.streakWait, math.min(day, days), days)
	local q = state.quests or {}
	local qClaim = math.max(0, q.claimable or 0)
	local qTxt = if qClaim > 0
		then fmt(t.questsReady, qClaim)
		else fmt(t.questsWait, q.done or 0, q.total or 0)
	return {
		item("gift", gTxt, readyG > 0, readyG, "daily"),
		item("spin", sTxt, sReady, if sReady then 1 else 0, "daily"),
		item("streak", stTxt, stReady, if stReady then 1 else 0, "daily"),
		item("quests", qTxt, qClaim > 0, qClaim, "quests"),
	}
end

return table.freeze(RetentionGoals)
