--!strict
-- The camera's way into the hub after the wipe (#1427): it starts high above and behind
-- where the default camera will sit, and eases into place while looking at the player.
-- Pure: `rbx` carries Vector3 so the Lune spec checks the maths.

local LoadingFly = {}

LoadingFly.SECONDS = 1.6
LoadingFly.RISE = 60 -- studs above the resting camera the fly-in starts
LoadingFly.BACK = 40 -- studs further from the player than the resting camera

-- Where the fly-in starts: the resting camera's position `rest`, pulled further from the
-- player at `focus` and raised. A camera right on the player has no "away", so it only rises.
function LoadingFly.from(rbx: any, rest: any, focus: any): any
	local away = rest - focus
	local back = if away.Magnitude > 1e-3 then away.Unit * LoadingFly.BACK else rbx.Vector3.zero
	return rest + back + rbx.Vector3.new(0, LoadingFly.RISE, 0)
end

return LoadingFly
