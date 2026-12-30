--!strict
-- CodeDesk (#1211): the Codes panel's pure rules. RedeemCode (Rules.redeem) and
-- ClaimGroupReward replies carry a `kind`; the panel shows that kind's line from one
-- translatable table, never raw server text. The group reward pays once per save to a member
-- of the game's group; the server checks IsInGroup and decides.
--
--   local v = CodeDesk.verdict(redeemRemote:InvokeServer(CodeDesk.clean(box.Text)))
local Rules = require("./Rules")

local CodeDesk = {}

CodeDesk.MAX_LEN = 20 -- a typed code's longest form; every spec code is shorter

-- Every player-facing line, one table so it can be translated (#156).
CodeDesk.TEXT = table.freeze({
	title = "Codes",
	box = "Enter a code",
	hint = "Type a code, then Redeem",
	redeem = "Redeem",
	wait = "Checking...",
	ok = "Code accepted!",
	accepted = "%s accepted!", -- the typed code, filtered for its typist by the server
	unknown = "That code doesn't work here.",
	expired = "That code has expired.",
	used = "You already used that code.",
	slow = "Slow down - try again soon.",
	oops = "Try again in a moment",
	stampOk = "Redeemed", -- the rubber stamp on a paid code
	stampNo = "Void",
	redeemed = "Redeemed", -- the stub strip's title (ui/CodeStubs)
	group = "Join the group",
	groupBody = "Join our group, then claim %s",
	join = "Join",
	claim = "Claim",
	claimed = "Claimed",
	joined = "Thanks for joining!",
	notMember = "Join the group first, then Claim.",
	busy = "Roblox didn't answer - try again.",
	prize = "+%d %s",
})

-- The reply kinds the server sends, each with its TEXT line.
CodeDesk.KINDS = {} :: { [string]: boolean }
for _, kind in
	{ "ok", "unknown", "expired", "used", "slow", "oops", "joined", "claimed", "notMember", "busy" }
do
	CodeDesk.KINDS[kind] = true
end
table.freeze(CodeDesk.KINDS)

export type Verdict = { ok: boolean, kind: string, text: string, tone: string, reward: any? }

-- A typed code as the box keeps it: trimmed, upper case, letters, digits, _ and - only, and
-- no longer than MAX_LEN (the server canonicalises again; this only tidies the box).
function CodeDesk.clean(text: any): string
	if type(text) ~= "string" then
		return ""
	end
	local code = string.upper((string.gsub(text, "[^%w_%-]", "")))
	return string.sub(code, 1, CodeDesk.MAX_LEN)
end

-- The panel's verdict on a server reply: its line and stamp tone. Anything that is not a
-- reply table, or names a kind outside KINDS, reads as "try again".
function CodeDesk.verdict(reply: any): Verdict
	if type(reply) ~= "table" or not CodeDesk.KINDS[reply.kind] then
		return { ok = false, kind = "oops", text = CodeDesk.TEXT.oops, tone = "close" }
	end
	local kind, line = reply.kind, (CodeDesk.TEXT :: any)[reply.kind]
	local ok = reply.ok == true and (kind == "ok" or kind == "joined")
	if ok and type(reply.code) == "string" and reply.code ~= "" then
		line = string.format(CodeDesk.TEXT.accepted, reply.code)
	end
	local tone = if ok then "buy" else "close"
	return { ok = ok, kind = kind, text = line, tone = tone, reward = reply.reward }
end

-- What a reward pays, for the stamp's prize line: "+250 Breeze" or the critter's name.
function CodeDesk.prize(config: any, reward: any): string?
	if type(reward) ~= "table" then
		return nil
	elseif type(reward.currency) == "string" and type(reward.amount) == "number" then
		return string.format(CodeDesk.TEXT.prize, reward.amount, reward.currency)
	elseif type(reward.pet) == "string" then
		return Rules.petName(config, reward.pet)
	end
	return nil
end

-- The group the reward is for: the spec's `groupId`, else the experience's owning group
-- (`creatorType` is Enum.CreatorType's name); nil hides the group card.
function CodeDesk.groupId(spec: any, creatorType: string, creatorId: number): number?
	if type(spec) ~= "table" then
		return nil
	elseif type(spec.groupId) == "number" and spec.groupId > 0 then
		return spec.groupId
	end
	return if creatorType == "Group" and creatorId > 0 then creatorId else nil
end

-- Server: claim the group reward for `data`. `inGroup` is IsInGroup's answer, nil when every
-- try errored. Pays once per save; marks `data.groupClaimed` before the grant.
function CodeDesk.claimGroup(spec: any, data: any, inGroup: boolean?): { [string]: any }
	if data.groupClaimed then
		return { ok = false, kind = "claimed" }
	elseif inGroup == nil then
		return { ok = false, kind = "busy" }
	elseif not inGroup then
		return { ok = false, kind = "notMember" }
	end
	data.groupClaimed = true
	local reward = { currency = spec.currency, amount = spec.amount }
	return { ok = true, kind = "joined", reward = reward }
end

return table.freeze(CodeDesk)
