--!strict
-- KitePaint (#1170): draws a kite, or the critters on its line, at one transparency, locally and
-- never sent. Parts take a LocalTransparencyModifier (it sits on top of their own transparency,
-- so a glass sail stays glassier); a Beam (the string) or Trail (the tail streamers) scales its
-- own sequence toward clear and gets it back at 0; a rope or a name tag shows until fully hidden.
-- client/KiteFade picks the transparency from shared/KiteView.
--
--   local paint = require(script.KitePaint).new(NumberSequence, NumberSequenceKeypoint)
--   paint(kiteModel, 0.75)

local KitePaint = {}

function KitePaint.new(NumberSequence: any, NumberSequenceKeypoint: any): (any, number) -> ()
	-- Each Beam, Trail, rope and tag's own value, kept so a clear restores it exactly.
	local own: { [any]: any } = setmetatable({}, { __mode = "k" }) :: any

	local function scaled(sequence: any, alpha: number): any
		local points = {}
		for _, k in sequence.Keypoints do
			local value = k.Value + (1 - k.Value) * alpha
			table.insert(points, NumberSequenceKeypoint.new(k.Time, value, k.Envelope))
		end
		return NumberSequence.new(points)
	end

	-- `root` and everything under it at `alpha`: 0 as built .. 1 gone.
	return function(root: any, alpha: number)
		for _, d in root:GetDescendants() do
			if d:IsA("BasePart") then
				d.LocalTransparencyModifier = alpha
			elseif d:IsA("Beam") or d:IsA("Trail") then
				own[d] = own[d] or d.Transparency
				d.Transparency = if alpha == 0 then own[d] else scaled(own[d], alpha)
			elseif d:IsA("RopeConstraint") or d:IsA("BillboardGui") then
				local key = if d:IsA("RopeConstraint") then "Visible" else "Enabled"
				if own[d] == nil then
					own[d] = d[key]
				end
				d[key] = own[d] and alpha < 1
			end
		end
	end
end

return table.freeze(KitePaint)
