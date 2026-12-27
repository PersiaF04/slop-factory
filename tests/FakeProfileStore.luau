-- In-memory stand-in for ProfileStore: one shared "DataStore" (`saved`) for every fake
-- server, session locks per key, and ProfileStore's steal-on-conflict behaviour. A profile whose
-- session ended (released or taken) no longer saves. `IsClosing` stands in for shutdown, and
-- `during(key)` runs inside a load, after the lock is taken, to stage races.
local function copy(value)
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for k, v in value do
		out[k] = copy(v)
	end
	return out
end

return function(saved: { [string]: any }, sessions: { [string]: any })
	local Fake = { failNext = false, IsClosing = false, during = nil :: ((key: string) -> ())? }

	function Fake.New(_name, template)
		local store = {}
		function store.StartSessionAsync(_self, key, params)
			if Fake.failNext or params.Cancel() then
				Fake.failNext = false
				return nil
			end
			if sessions[key] then
				sessions[key]:EndSession() -- the other server loses the session
			end
			local listeners = {}
			local profile = { Data = copy(saved[key] or template), AddUserId = function() end }
			profile.LastSavedData = copy(profile.Data)
			profile.OnSessionEnd = {
				Connect = function(_, fn)
					table.insert(listeners, fn)
				end,
			}
			function profile.Save(p)
				if not Fake.saveFails and sessions[key] == p then
					saved[key], p.LastSavedData = copy(p.Data), copy(p.Data)
				end
			end
			function profile.EndSession(p)
				if sessions[key] ~= p then
					return
				end
				saved[key], sessions[key], p.LastSavedData = copy(p.Data), nil, copy(p.Data)
				for _, fn in listeners do
					fn()
				end
			end
			sessions[key] = profile
			if Fake.during then
				Fake.during(key)
			end
			return profile
		end
		return store
	end

	return Fake
end
