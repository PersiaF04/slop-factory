local Leaderboards = require("../packages/framework/src/Leaderboards")

-- In-memory OrderedDataStore with the methods and page object Roblox provides.
local function fakeStore()
	local store = { data = {}, reads = 0, fail = false }
	function store.SetAsync(self, key: string, value: number)
		self.data[key] = value
	end
	function store.UpdateAsync(self, key: string, transform: (number?) -> number?)
		assert(not self.fail, "DataStore throttled")
		local value = transform(self.data[key])
		if value ~= nil then
			self.data[key] = value
		end
	end
	function store.GetAsync(self, key: string): number?
		self.reads += 1
		assert(not self.fail, "DataStore throttled")
		return self.data[key]
	end
	function store.GetSortedAsync(self, ascending: boolean, pageSize: number)
		self.reads += 1
		assert(not self.fail, "DataStore throttled")
		local sorted = {}
		for key, value in self.data do
			table.insert(sorted, { key = key, value = value })
		end
		table.sort(sorted, function(a, b)
			return if ascending then a.value < b.value else a.value > b.value
		end)
		local pages = { start = 1, IsFinished = #sorted <= pageSize }
		function pages.GetCurrentPage(p)
			return { table.unpack(sorted, p.start, math.min(#sorted, p.start + pageSize - 1)) }
		end
		function pages.AdvanceToNextPageAsync(p)
			store.reads += 1
			p.start += pageSize
			p.IsFinished = p.start + pageSize > #sorted
		end
		return pages
	end
	return store
end

return function(t)
	local clock = 0
	local options = {
		pageSize = 2,
		maxPages = 4,
		ttl = 60,
		now = function()
			return clock
		end,
	}

	t.test("global board pages highest first with running ranks", function()
		local store = fakeStore()
		local board = Leaderboards.new(store, options)
		for userId, score in { 50, 10, 40, 30, 20.7 } do
			t.expect(board.submit(userId, score))
		end
		local first, second, third = board.top(1), board.top(2), board.top(3)
		t.expect(first[1].userId == 1 and first[2].userId == 3 and first[2].rank == 2)
		t.expect(second[1].userId == 4 and second[2].score == 20 and second[2].rank == 4)
		t.expect(#third == 1 and third[1].userId == 2 and third[1].rank == 5)
		t.expect(#board.top(4) == 0, "past the end is empty")
		local reads = store.reads
		t.expect(
			#board.top(5) == 0 and #board.top(0) == 0 and store.reads == reads,
			"beyond maxPages reads nothing"
		)
	end)

	t.test("global reads are cached until the ttl passes", function()
		local store = fakeStore()
		local board = Leaderboards.new(store, options)
		board.submit(1, 5)
		board.top(1)
		board.submit(2, 9)
		t.expect(board.top(1)[1].userId == 1 and store.reads == 1, "cached")
		clock += 60
		t.expect(board.top(1)[1].userId == 2 and store.reads == 2, "refreshed")
	end)

	t.test("failed read serves the last cached page", function()
		local store = fakeStore()
		local board = Leaderboards.new(store, options)
		board.submit(1, 5)
		board.top(1)
		clock += 60
		store.fail = true
		t.expect(board.top(1)[1].userId == 1)
		t.expect(#Leaderboards.new(store, options).top(1) == 0, "nothing cached yet")
	end)

	t.test("friends board ranks only the given players, cached per player", function()
		local store = fakeStore()
		local board = Leaderboards.new(store, options)
		board.submit(1, 5)
		board.submit(2, 9)
		board.submit(3, 100)
		local ranked = board.friends({ 1, 2, 4 })
		t.expect(#ranked == 3 and ranked[1].userId == 2 and ranked[2].userId == 1)
		t.expect(ranked[3].userId == 4 and ranked[3].score == 0 and ranked[3].rank == 3)
		board.friends({ 1, 2 })
		t.expect(store.reads == 3, "second view reads nothing")
		local slow = table.clone(options)
		slow.friendsTtl = 300
		local kept = Leaderboards.new(store, slow)
		kept.friends({ 1 })
		clock += 120
		kept.friends({ 1 })
		t.expect(store.reads == 4, "friendsTtl outlasts ttl")
	end)

	-- Fake remote pair: the guard's handler is captured on connect; FireClient records.
	local function fakeRemotes()
		local remote = { replies = {} }
		local request = {
			OnServerEvent = {
				Connect = function(_, fn)
					remote.handler = fn
				end,
			},
		}
		local sync = {
			FireClient = function(_, player, payload)
				table.insert(remote.replies, { player = player, payload = payload })
			end,
		}
		return remote, { LeaderboardRequest = request, LeaderboardSync = sync }
	end

	t.test("serve replies with the page, friends and the caller's own row", function()
		local remote, remotes = fakeRemotes()
		local board = Leaderboards.new(fakeStore(), options)
		board.submit(1, 50)
		board.submit(2, 40)
		board.submit(3, 30)
		board.submit(7, 10)
		Leaderboards.serve(remotes, { topCash = board }, {
			friendsOf = function(player)
				return if player.UserId == 7 then { 3 } else {}
			end,
		})
		local player = { UserId = 7 }
		remote.handler(player, "topCash", 1)
		local reply = remote.replies[1].payload
		t.expect(reply.board == "topCash" and reply.page == 1)
		t.expect(#reply.entries == 2 and reply.entries[1].userId == 1, "top page")
		t.expect(reply.mine.userId == 7 and reply.mine.score == 10)
		t.expect(reply.mine.rank == 2, "ranked second among {7, 3}")
	end)

	t.test("raise only ever lifts a score; a failed write reports false", function()
		local store = fakeStore()
		local board = Leaderboards.new(store, options)
		t.expect(board.raise(1, 30.9) and store.data["1"] == 30)
		t.expect(board.raise(1, 12) and store.data["1"] == 30, "a lower score keeps the stored one")
		store.fail = true
		t.expect(not board.raise(1, 99) and store.data["1"] == 30)
	end)

	t.test("serve names the rows and reports each served request", function()
		local remote, remotes = fakeRemotes()
		local board = Leaderboards.new(fakeStore(), options)
		board.submit(1, 50)
		local asked, served = {}, {}
		Leaderboards.serve(remotes, { topCash = board }, {
			names = function(ids)
				asked = ids
				return { ["1"] = "Ada" }
			end,
			onRequest = function(_, boardId)
				table.insert(served, boardId)
			end,
		})
		remote.handler({ UserId = 7 }, "topCash", 1)
		local reply = remote.replies[1].payload
		t.expect(reply.names["1"] == "Ada" and asked[1] == 7 and asked[2] == 1)
		t.expect(#served == 1 and served[1] == "topCash")
	end)

	t.test("serve rejects bad pages and unknown boards, and rate limits", function()
		local player = { UserId = 7 }
		local board = Leaderboards.new(fakeStore(), options)
		local invalid, remotes = fakeRemotes()
		Leaderboards.serve(remotes, { topCash = board }, { maxPages = 2 })
		invalid.handler(player, "topCash", 99)
		invalid.handler(player, "missing", 1)
		invalid.handler(player, "topCash")
		t.expect(#invalid.replies == 0, "invalid calls produce nothing")
		local limited, remotes2 = fakeRemotes()
		Leaderboards.serve(remotes2, { topCash = board })
		for _ = 1, 4 do
			limited.handler(player, "topCash", 1)
		end
		t.expect(#limited.replies == 4, "burst of four allowed")
		limited.handler(player, "topCash", 1)
		t.expect(#limited.replies == 4, "fifth call inside the window is dropped")
	end)
end
