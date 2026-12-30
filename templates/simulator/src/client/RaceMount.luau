--!strict
-- RaceMount (#1756 R2, #1862, #1902 R12): mounts the whole race client off the
-- pad — view, flyer, remote/bot rigs, course, tutor — so init.client stays
-- under the ClientSplit cap. The server still owns progress, places, gems.
local RaceMount = {}

function RaceMount.mount(env: any, remotes: any)
	-- The course streams Persistent (#1630): wait on it before layers.mount and
	-- hand the mounts the pad — its CFrame aims the tube the mover flies.
	local course = workspace:WaitForChild("World"):WaitForChild("Minigames"):WaitForChild("Race")
	local pad = course:WaitForChild("RacePad") :: BasePart
	require(script.Parent.RaceView).mount(env, remotes, pad)
	require(script.Parent.RaceFly).mount(env, remotes, pad) -- the kite carries the character too
	require(script.Parent.RaceRigs).mount(env, remotes, pad) -- remote + bot gliders (#1902 R12)
	require(script.Parent.RaceCourse).mount(env, remotes, pad, require(script.Parent.RingBodies)) -- the tube
	require(script.Parent.RaceTutor).mount(env, remotes, pad) -- first-run ghost guide + overlay
	require(script.Parent.RacePodium).mount(env, remotes, pad) -- finish podium & camera beat
	require(script.Parent.ui.RaceLobbyCard).mount(env) -- pre-race lobby seats + countdown card
	require(script.Parent.ui.RaceMinimap).mount(env) -- the top-band progress strip
	require(script.Parent.RaceJuice).mount(env, remotes, pad) -- ring chime, boost wind, finish confetti
end

return RaceMount
