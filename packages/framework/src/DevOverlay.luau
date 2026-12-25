--!strict
-- DEV-only tuning overlay (#587): an Iris window (vendor/Iris, MIT, SirMallard/Iris 2.5.1) with
-- the player's currency rate, multipliers, the event clock and the goal rail. Read-only: it shows
-- what the client already sees and never sends anything, so the server stays authoritative.
-- Iris is required only inside mount(), after the gate, and only template Studio projects map
-- it (ReplicatedStorage.DevVendor.Iris); golden games never ship it.
local DevOverlay = {}

DevOverlay.WINDOW = 60 -- seconds of samples behind the per-minute rate

-- Studio, or the game's DEV place. A live place (or no DEV id yet) never shows the overlay.
function DevOverlay.enabled(placeId: number, devPlaceId: number?, isStudio: boolean): boolean
	return isStudio or (devPlaceId ~= nil and placeId == devPlaceId)
end

export type Rate = { samples: { { at: number, value: number } } }

function DevOverlay.rate(): Rate
	return { samples = {} }
end

-- Record `value` at `now` and return the gain per minute over the last WINDOW seconds.
-- Spending shows as a lower rate, never below zero.
function DevOverlay.sample(rate: Rate, now: number, value: number): number
	local samples = rate.samples
	if #samples == 0 or now - samples[#samples].at >= 1 then -- one sample a second, not a frame
		table.insert(samples, { at = now, value = value })
	end
	while #samples > 1 and now - samples[1].at > DevOverlay.WINDOW do
		table.remove(samples, 1)
	end
	local first = samples[1]
	local span = now - first.at -- the latest value counts even between samples
	if span <= 0 then
		return 0
	end
	return math.max(0, value - first.value) / span * 60
end

-- Client: draw `rows()` every frame in one Iris window. `gate` is DevOverlay.enabled's answer;
-- `iris` the vendored ModuleScript (nil when the place doesn't map it). Returns whether it mounted.
function DevOverlay.mount(gate: boolean, iris: ModuleScript?, title: string, rows: () -> { string })
	if not gate or not iris then
		return false
	end
	local Iris = (require :: any)(iris).Init()
	Iris:Connect(function()
		Iris.Window({ title })
		for _, row in rows() do
			Iris.Text({ row })
		end
		Iris.End()
	end)
	return true
end

return DevOverlay
