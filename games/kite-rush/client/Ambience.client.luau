-- World ambience (#1168): runs the framework Animator over the map's tagged dressing, so the
-- updrafts and windmill sails Spin, waterfalls, beacons and gates Pulse, and ribbons Sway and
-- Bob. Parts are caught as they stream in and dropped as they stream out; the Patchwork Sky's
-- tilt moves them on the server and the Animator takes that pose as their new rest.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Animator = require(ReplicatedStorage.Framework.world.Animator)

Animator.start({
	tags = {
		getTagged = function(tag)
			return CollectionService:GetTagged(tag)
		end,
		tagAdded = function(tag)
			return CollectionService:GetInstanceAddedSignal(tag)
		end,
		tagRemoved = function(tag)
			return CollectionService:GetInstanceRemovedSignal(tag)
		end,
	},
	step = RunService.Heartbeat,
	bulk = function(parts, cframes)
		workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end,
	-- The whole map, islands at up to ~3000 studs out: a drifting cloud wraps at its edge.
	bounds = { min = { X = -4000, Y = -200, Z = -3000 }, max = { X = 4000, Y = 1200, Z = 4500 } },
}).mount()
