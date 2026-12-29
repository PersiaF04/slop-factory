-- Prepended to every scenario snippet (tools/capture/scenarios.mjs wrap). Keep it small.
--# selene: allow(unused_variable)
local Players = game:GetService("Players")
local function waitFor(fn, timeout)
	local t = os.clock()
	repeat
		local v = fn()
		if v then
			return v
		end
		task.wait(0.25)
	until os.clock() - t > (timeout or 10)
	return nil
end
local function player()
	return Players.LocalPlayer or Players:GetPlayers()[1]
end
local function root()
	local p = player()
	return p and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
end
-- Client: fire GoMinigame with `id` and wait for its GoReply; ok, or the refusal's reason.
local function go(id)
	local remotes = game:GetService("ReplicatedStorage"):WaitForChild("Remotes", 10)
	local reply
	local c = remotes.GoReply.OnClientEvent:Connect(function(r)
		reply = r
	end)
	remotes.GoMinigame:FireServer(id)
	waitFor(function()
		return reply
	end, 10)
	c:Disconnect()
	if not reply then
		return false, "no GoReply in 10 s"
	end
	local why = `{reply.why} (left {reply.left or "-"}, unlock {reply.unlock or "-"})`
	return reply.ok, if reply.ok then id else why
end
-- Server: the player's root within `studs` of the part or model called `name`.
local function near(name, studs)
	local at = workspace:FindFirstChild(name, true)
	local r = waitFor(root, 10)
	if not at or not r then
		return false, if at then "no character" else `no {name} in workspace`
	end
	local d = (r.Position - at:GetPivot().Position).Magnitude
	return d <= studs, `{math.floor(d)} studs from {name}`
end
