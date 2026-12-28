local Theme = require("../templates/simulator/src/shared/Theme")
local Atlas = require("../templates/simulator/src/shared/Atlas")
local AtlasMap = require("../templates/simulator/src/client/ui/AtlasMap")
local roblox = require("@lune/roblox") :: any
local taps = {}
local api = AtlasMap.mount({
	rbx = roblox, Theme = Theme, tokens = Theme.base, Atlas = Atlas,
	tap = function(b, f) taps[b] = f end,
	layer = roblox.Instance.new("Frame"),
})
api.set({ at = 5, stars = {} })
api.scrollTo(5)
local node = api.scroll:FindFirstChild("Lv3")
print("by FindFirstChild:", node, node and node.Name)
print("by .Lv3:", api.scroll.Lv3)
local n = 0 for _ in taps do n += 1 end print("taps registered:", n)
print("tap for node:", node and taps[node])
