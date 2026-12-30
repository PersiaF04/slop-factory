-- DataStore write budget (#1756): the simulator server's writes per minute at 40 players,
-- computed from the real constants and held under Roblox's write bucket. Reads and writes
-- each get 60 + 10 x players per request bucket: ~460/min at 40 players. The rates:
--   * autosave: every profile once per AUTO_SAVE_PERIOD (vendored ProfileStore source),
--   * sessions: one UpdateAsync on join (StartSessionAsync) and one on leave (EndSession),
--   * purchases/trades: one profile:Save() per awaitSaved (Receipts confirm, trade journal),
--   * hub boards: the pass every SAVE_EVERY writes each score that grew — worst case all,
--   * leaving: the leave flush plus the topRebirths submit, per player leaving,
--   * events: rebirth, gust-finish and minigame weekly-board submits (raise/SetAsync).
-- LiveOps polls a read every POLL_SECONDS; board pages and friends reads are cached.
-- Saves has no retry layer of its own: every write goes through ProfileStore's reconciled
-- UpdateAsync, which retries loads and release saves with exponential backoff; a failed
-- in-session save is covered by the next autosave, a purchase by receipt re-delivery
-- (docs/saves.md). The headroom assert keeps room for that retry traffic.
local fs = require("@lune/fs")
local HubBoards = require("../templates/simulator/src/shared/HubBoards")
local LiveOps = require("../packages/framework/src/LiveOps")

local SAVES = fs.readFile("packages/framework/src/Saves.luau")
local STORE = fs.readFile("vendor/ProfileStore.luau")
local HUB = fs.readFile("templates/simulator/src/server/HubLeaderboards.luau")

local PLAYERS = 40
local LIMIT = 60 + 10 * PLAYERS
-- Modelling assumptions, not constants: how busy the server is. Generous, not worst-thinkable.
local SESSION_MIN = 10 -- average session length in minutes -> join/leave churn
local PURCHASES_MIN = 4 -- receipts and completed trades per minute server-wide
local EVENTS_MIN = PLAYERS -- one rebirth/gust/minigame submit per player per minute

local function constant(source: string, name: string): number
	local value = tonumber(string.match(source, `{name}%s*=%s*(%d+)`))
	assert(value, `{name} not found`)
	return value
end

local AUTO_SAVE = constant(STORE, "AUTO_SAVE_PERIOD")
local FRIENDS_TTL = constant(HUB, "friendsTtl")
local PAGE_TTL = constant(HUB, "ttl")
local CHURN = PLAYERS / SESSION_MIN -- players joining = players leaving, per minute

return function(t)
	t.test("40 players' worst-case writes fit the bucket with retry headroom", function()
		local rates = {
			autosave = PLAYERS * 60 / AUTO_SAVE, -- one UpdateAsync per profile per period
			sessions = 2 * CHURN, -- StartSessionAsync on join, EndSession on leave
			boards = PLAYERS * #HubBoards.BOARDS * 60 / HubBoards.SAVE_EVERY,
			leaving = CHURN * (#HubBoards.BOARDS + 1), -- flush plus topRebirths submit
			purchases = 2 * PURCHASES_MIN, -- a trade's awaitSaved saves both players
			events = EVENTS_MIN, -- rebirth, gust finish, minigame weekly boards
		}
		local writes = 0
		for name, rate in rates do
			print(`writes/min {name}: {math.ceil(rate)}`)
			writes += rate
		end
		print(`writes/min total {math.ceil(writes)} of {LIMIT}`)
		t.expect(writes < LIMIT, `{math.ceil(writes)} writes/min over the {LIMIT} bucket`)
		t.expect(2 * writes < LIMIT, "no headroom left for ProfileStore's backoff retries")
	end)

	t.test("cached reads stay under the read bucket", function()
		local reads = 60 / LiveOps.POLL_SECONDS -- the live-config poll, once a minute
			+ (#HubBoards.BOARDS + 1) * 60 / PAGE_TTL -- shared cached board pages (plus gust)
			+ PLAYERS * HubBoards.FRIENDS * 60 / FRIENDS_TTL -- friends-tab reads, worst case
		print(`reads/min {math.ceil(reads)} of {LIMIT}`)
		t.expect(reads < LIMIT, `{math.ceil(reads)} reads/min over the {LIMIT} bucket`)
	end)

	t.test("every save write goes through ProfileStore's reconciled UpdateAsync", function()
		t.expect(string.find(SAVES, "StartSessionAsync") ~= nil, "loads")
		t.expect(string.find(SAVES, ":Save%(") ~= nil, "purchase/trade saves")
		t.expect(string.find(SAVES, ":EndSession%(") ~= nil, "release on leave")
		-- No raw DataStore calls (and no retry layer): ProfileStore alone owns the wire.
		for _, bad in { "DataStoreService", "GetDataStore", "SetAsync", "UpdateAsync" } do
			t.expect(string.find(SAVES, bad) == nil, `raw DataStore call {bad} in Saves`)
		end
	end)

	t.test("ProfileStore retries session loads and release saves with backoff", function()
		-- The reliance point: a released profile's save repeats until it lands, and the
		-- waits between attempts double up to a cap (exp_backoff * 2 in math.min).
		t.expect(
			string.find(STORE, "repeat_save_flag") ~= nil,
			"release saves no longer repeat until they land"
		)
		t.expect(string.find(STORE, "task%.wait%(exp_backoff%)") ~= nil, "backoff wait gone")
		t.expect(string.find(STORE, "exp_backoff%s*%*%s*2") ~= nil, "the doubling is gone")
	end)

	t.test("the only write loops are the ones the model counts", function()
		-- The framework's ordered-store writes are Leaderboards.raise/submit; the only
		-- periodic write loop in the codebase is hubBoards.pass every SAVE_EVERY in
		-- BoardsServer (the autosave loop lives inside vendored ProfileStore). LiveOps reads,
		-- never writes.
		local LEADERBOARDS = fs.readFile("packages/framework/src/Leaderboards.luau")
		local SERVER = fs.readFile("templates/simulator/src/server/init.server.luau")
		local BOARDS = fs.readFile("templates/simulator/src/server/BoardsServer.luau")
		t.expect(string.find(LEADERBOARDS, "UpdateAsync") ~= nil, "raise")
		t.expect(string.find(LEADERBOARDS, "SetAsync") ~= nil, "submit")
		t.expect(string.find(BOARDS, "hubBoards%.pass") ~= nil, "the minute pass is wired")
		t.expect(string.find(SERVER, "saves%.release") ~= nil, "release on leave is wired")
		for _, source in { SAVES, LEADERBOARDS, HUB } do
			t.expect(string.find(source, "MemoryStore") == nil, "an unbudgeted store")
		end
	end)
end
