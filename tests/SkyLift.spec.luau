-- The Sky Lift (#981): a pad and updraft beside the hatch station, landing on the fortress deck.
local roblox = require("@lune/roblox")
local SkyLift = require("../templates/simulator/src/server/SkyLift")

local v = roblox.Vector3.new

return function(t)
	t.test("a ride lands just over the deck, in front of the Sovereign", function()
		local deck = roblox.CFrame.new(0, 262, 300)
		local landing = SkyLift.landing(roblox, deck)
		t.expect((landing.Position - v(0, 267, 340)).Magnitude < 1e-3, "5 up, 40 in front")
		t.expect(landing.LookVector.Z > 0.99, "facing the chunks (+Z)")
	end)
	t.test("the lift is a walkable neon pad under a see-through updraft", function()
		local lift = SkyLift.build(roblox, roblox.CFrame.new(10, 50, 0))
		local pad, draft = lift:FindFirstChild("Pad") :: any, lift:FindFirstChild("Updraft") :: any
		t.expect(lift.PrimaryPart == pad and pad.CanCollide and pad.Anchored, "the pad is the root")
		t.expect(pad.CFrame.Position == v(10, 50.5, 0), "its base sits at the spot")
		t.expect(not draft.CanCollide and not draft.CanTouch, "the updraft never blocks or rides")
		t.expect(draft.Transparency >= 0.5, "see-through")
	end)
end
