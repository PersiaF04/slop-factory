-- The Defence strip's membership machine (#1611): joined clears when the run is done, when
-- the server's breeze row drops the player, off the arena island, and on respawn — and a
-- stale pre-ack sync can't cancel a prompt still in flight.
local DefenceSession = require("../templates/simulator/src/client/DefenceSession")

return function(t)
	local me = { Name = "Tester" }
	local function run(wave: number)
		return { phase = "wave", wave = wave, breeze = { [me] = 120 } }
	end
	t.test("a prompt joins; an ack sets seen; done, drop, away and respawn all clear", function()
		local s = DefenceSession.new(me)
		t.expect(not s.inRun(), "starts out of the run")
		s.see(run(7)) -- someone else's run: breeze[me] is there but we never prompted
		t.expect(not s.inRun(), "server-side membership alone never shows the strip")
		s.see({ phase = "wave", wave = 7, breeze = {} })
		s.hit()
		t.expect(s.inRun(), "the prompt joins optimistically")
		s.see({ phase = "wave", wave = 7, breeze = {} }) -- stale pre-ack snapshot
		t.expect(s.inRun(), "a sync predating our join can't cancel it")
		s.see(run(7))
		t.expect(s.inRun(), "the server's breeze row acks the join")
		s.near(false)
		t.expect(not s.inRun(), "walking off the island ends it")
		s.hit()
		s.see(run(8))
		s.see({ phase = "wave", wave = 8, breeze = {} }) -- the server dropped us mid-run
		t.expect(not s.inRun(), "a dropped breeze row clears it once seen")
		s.hit()
		s.see(run(8))
		s.see({ phase = "done", wave = 8, cleared = 8, lives = 4, breeze = { [me] = 200 } })
		t.expect(not s.inRun(), "a done run clears it")
		s.hit()
		s.reset()
		t.expect(not s.inRun(), "respawn clears it")
	end)
	t.test("leaving the island keeps the server's ack; re-prompting rejoins", function()
		local s = DefenceSession.new(me)
		s.hit()
		s.see(run(3))
		s.near(false)
		s.hit() -- back on the pad: the run still banks our Breeze
		s.see(run(3))
		t.expect(s.inRun(), "re-prompting on the island rejoins the same run")
	end)

	t.test(
		"a Go from the Minigames card joins through the server's session mark (#2173)",
		function()
			local s = DefenceSession.new(me)
			s.entered("obby")
			t.expect(not s.inRun(), "another minigame's mark is not a Defence join")
			s.entered("defence")
			s.see(run(2))
			t.expect(s.inRun(), "the menu entrant sees the HUD with no pad prompt")
			s.near(false)
			t.expect(not s.inRun(), "the arena check still ends it")
			s.entered(nil)
			t.expect(not s.inRun(), "the mark clearing never rejoins")
			-- The view wires the mark: without it the gate opens only on the pad's prompt.
			local view =
				require("@lune/fs").readFile("templates/simulator/src/client/DefenceView.luau")
			t.expect(
				string.find(view, "GetAttributeChangedSignal(mark)", 1, true) ~= nil
					and string.find(view, "session.entered(me:GetAttribute(mark))", 1, true)
						~= nil,
				"DefenceView feeds the session mark to the gate"
			)
		end
	)
end
