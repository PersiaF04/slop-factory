-- Instance stand-ins for the kite view specs (#1170): a tree with IsA, GetDescendants,
-- FindFirstChild and attributes, signals, and NumberSequence / NumberSequenceKeypoint.
local KiteFakes = {}

function KiteFakes.signal()
	local s = { fns = {} }
	function s.Connect(_, fn)
		table.insert(s.fns, fn)
	end
	function s.Fire(_, ...)
		for _, fn in s.fns do
			fn(...)
		end
	end
	return s
end

function KiteFakes.node(class: string, props: any?)
	local n = props or {}
	n.ClassName, n.kids, n.DescendantAdded = class, {}, KiteFakes.signal()
	function n.IsA(_, c)
		return c == class or c == "BasePart" and class == "Part"
	end
	function n.GetDescendants(self)
		local all = {}
		for _, k in self.kids do
			table.insert(all, k)
			for _, d in k:GetDescendants() do
				table.insert(all, d)
			end
		end
		return all
	end
	function n.GetChildren(self)
		return self.kids
	end
	function n.FindFirstChild(self, name)
		for _, k in self.kids do
			if k.Name == name then
				return k
			end
		end
		return nil
	end
	function n.GetAttribute(self, key)
		return self.attrs and self.attrs[key]
	end
	return n
end

function KiteFakes.add(parent, child)
	table.insert(parent.kids, child)
	return child
end

KiteFakes.Key = {
	new = function(time, value, envelope)
		return { Time = time, Value = value, Envelope = envelope }
	end,
}
KiteFakes.Seq = {
	new = function(points)
		return { Keypoints = points }
	end,
}

-- A NumberSequence from `first` to `last`.
function KiteFakes.ramp(first: number, last: number)
	return KiteFakes.Seq.new({ KiteFakes.Key.new(0, first, 0), KiteFakes.Key.new(1, last, 0) })
end

return KiteFakes
