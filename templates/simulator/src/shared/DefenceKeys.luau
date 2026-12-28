--!strict
-- DefenceSync's per-player rows (#1611). A RemoteEvent turns Instance dictionary keys into
-- strings like "<Instance> (Name)", so the server keys `breeze` by UserId string and each
-- client decodes its own row back to `{ [me] = value }` before the HUD and session read it.
local DefenceKeys = {}

function DefenceKeys.key(player: any): string
	return tostring(player.UserId)
end

-- The server's map keyed by Player, re-keyed for the wire.
function DefenceKeys.encode(rows: { [any]: number }): { [string]: number }
	local out = {}
	for player, value in rows do
		out[DefenceKeys.key(player)] = value
	end
	return out
end

-- The wire state with `breeze` keyed by `me` again: only this client's row survives.
function DefenceKeys.decode(state: any, me: any): any
	if type(state) ~= "table" or type(state.breeze) ~= "table" then
		return state
	end
	local out = table.clone(state)
	local mine = state.breeze[DefenceKeys.key(me)]
	out.breeze = if mine ~= nil then { [me] = mine } else {}
	return out
end

return DefenceKeys
