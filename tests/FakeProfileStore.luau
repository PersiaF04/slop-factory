-- In-memory stand-in for ProfileStore: one shared "DataStore" (`saved`) for every fake
-- server, session locks per key, and ProfileStore's steal-on-conflict behaviour.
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
	local Fake = { failNext = false }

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
				if not Fake.saveFails then
					saved[key], p.LastSavedData = copy(p.Data), copy(p.Data)
				end
			end
			function profile.EndSession(p)
				saved[key], sessions[key] = copy(p.Data), nil
				for _, fn in listeners do
					fn()
				end
			end
			sessions[key] = profile
			return profile
		end
		return store
	end

	return Fake
end
