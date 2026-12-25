--!strict
-- Cleanup bag for client panels (#581). Adapted from https://github.com/Sleitnick/RbxUtil
-- (Trove, MIT, Copyright (c) 2026 Stephen Leitnick; keyed-cleanup idea from
-- howmanysmall/Janitor, MIT). add() collects connections, Instances, functions and
-- threads; clean() releases them newest-first, so a panel's unmount leaks nothing.

local Cleanup = {}
Cleanup.__index = Cleanup

export type Bag = {
	_items: { any },
	_cleaning: boolean,
	_done: boolean,
	add: (Bag, item: any) -> any,
	connect: (Bag, signal: any, fn: (...any) -> ()) -> any,
	clean: (Bag) -> (),
}

function Cleanup.new(): Bag
	return (setmetatable({ _items = {}, _cleaning = false, _done = false }, Cleanup) :: any) :: Bag
end

local function release(item: any)
	if type(item) == "function" then
		item()
	elseif type(item) == "thread" then
		(coroutine :: any).close(item) -- coroutine.close: Lune has no `task` global
	elseif type(item) == "table" then
		-- Lune spec fakes mirror Roblox handles as plain tables.
		if item.Disconnect then
			item:Disconnect()
		elseif item.Destroy then
			item:Destroy()
		end
	else
		local kind = (typeof :: any)(item)
		if kind == "RBXScriptConnection" then
			item:Disconnect()
		elseif kind == "Instance" then
			item:Destroy()
		end
	end
end

function Cleanup.add(self: Bag, item: any): any
	assert(not self._cleaning, "Cleanup: cannot add during clean")
	assert(not self._done, "Cleanup: cannot add after clean")
	if item ~= nil then
		table.insert(self._items, item)
	end
	return item
end

function Cleanup.connect(self: Bag, signal: any, fn: (...any) -> ()): any
	return self:add(signal:Connect(fn))
end

-- Releases every item newest-first. Safe to call twice; the bag is spent after.
function Cleanup.clean(self: Bag)
	if self._done or self._cleaning then
		return
	end
	self._cleaning = true
	for i = #self._items, 1, -1 do
		release(self._items[i])
	end
	table.clear(self._items)
	self._cleaning, self._done = false, true
end

return Cleanup
