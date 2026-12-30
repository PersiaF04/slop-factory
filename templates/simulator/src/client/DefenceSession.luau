--!strict
-- Critter Defence run membership (#1611): the tiny state machine behind the HUD strip's
-- `joined` gate. The join prompt is optimistic — the server's `state.breeze[me]` row is the
-- acknowledgement; a strip that stayed up after the run ended, after the player was dropped
-- or walked off the island, or across a respawn was the bug this fixes. Pure logic: the
-- spec drives it with tables, DefenceView wires the real signals.
local DefenceSession = {}

function DefenceSession.new(me: any)
	local s = { joined = false, seen = false }
	local api = {}

	function api.hit() -- the pad's prompt fired; inRun until the sync says otherwise
		s.joined = true
	end

	-- Each DefenceSync: a `done` phase or a dropped breeze row (the server removed the
	-- player) ends membership. `seen` only sets once the server has echoed our join, so a
	-- stale pre-ack snapshot can't clear a prompt still in flight.
	function api.see(state: any)
		if not state then
			return
		end
		if state.phase == "done" then
			s.joined, s.seen = false, false
			return
		end
		local member = state.breeze ~= nil and state.breeze[me] ~= nil
		if s.joined and member then
			s.seen = true
		elseif s.seen and not member then
			s.joined, s.seen = false, false
		end
	end

	-- `inside` is the view's arena check; off the island the strip lets go until the
	-- player prompts the pad again (the server still banks their run Breeze).
	function api.near(inside: boolean)
		if s.joined and not inside then
			s.joined = false
		end
	end

	-- The server's session mark (MinigameSession.ATTR): a Go on the Minigames card joins on
	-- the server with no pad prompt, so "defence" landing on the player joins as a hit does
	-- (#2173). The arena check and the sync's acks still end it as before.
	function api.entered(id: string?)
		if id == "defence" then
			s.joined = true
		end
	end

	function api.reset() -- respawn: the strip never survives a new character
		s.joined, s.seen = false, false
	end

	function api.inRun(): boolean
		return s.joined
	end
	return api
end

return DefenceSession
