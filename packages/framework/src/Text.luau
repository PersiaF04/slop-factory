--!strict
-- Player-typed text shown to others (pet names, signs, trade notes) must pass
-- TextService filtering. Every call retries, then hides the text (returns "") on failure.

-- `filter(text, fromUserId)` returns a TextFilterResult; injectable for tests.
export type Filter = (text: string, fromUserId: number) -> any
export type Options = { attempts: number?, wait: ((seconds: number) -> ())? }

local Text = {}

Text.HIDDEN = ""

local function robloxFilter(text: string, fromUserId: number): any
	local service = (game :: any):GetService("TextService")
	return service:FilterStringAsync(text, fromUserId, (Enum :: any).TextFilterContext.PublicChat)
end

function Text.new(filter: Filter?, options: Options?)
	local run = filter or robloxFilter
	local opts: Options = options or {}
	local attempts = opts.attempts or 3
	local pause = opts.wait or function(seconds: number)
		task.wait(seconds)
	end
	local self = {}

	-- Calls `read(result)` on a fresh filter result, retrying with backoff.
	local function filtered(
		text: string,
		fromUserId: number,
		read: (any) -> string
	): (string, boolean)
		for attempt = 1, attempts do
			local ok, value = pcall(function()
				return read(run(text, fromUserId))
			end)
			if ok and type(value) == "string" then
				return value, true
			end
			if attempt < attempts then
				pause(0.5 * 2 ^ (attempt - 1))
			end
		end
		return Text.HIDDEN, false
	end

	-- Text everyone in the server may see (signs, pet names over heads).
	function self.broadcast(text: string, fromUserId: number): (string, boolean)
		return filtered(text, fromUserId, function(result)
			return result:GetNonChatStringForBroadcastAsync()
		end)
	end

	-- Text shown to one player (trade notes, private messages).
	function self.forUser(text: string, fromUserId: number, toUserId: number): (string, boolean)
		return filtered(text, fromUserId, function(result)
			return result:GetNonChatStringForUserAsync(toUserId)
		end)
	end

	return self
end

return Text
