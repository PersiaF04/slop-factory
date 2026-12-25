-- Cleanup (#581): the panel cleanup bag — each kind is released once, newest first,
-- a second clean() is a no-op and adding during clean errors.
local Cleanup = require("../packages/framework/src/Cleanup")

return function(t)
	t.test("clean releases each kind once, newest first; a second clean() is a no-op", function()
		local order, again = {}, 0
		local bag = Cleanup.new()
		bag:add({
			Disconnect = function()
				table.insert(order, "conn")
			end,
		})
		bag:add({
			Destroy = function()
				table.insert(order, "inst")
			end,
		})
		bag:add(function()
			table.insert(order, "fn")
			again += 1
		end)
		local worker = coroutine.create(function()
			coroutine.yield()
		end)
		coroutine.resume(worker) -- parked mid-function, so cancel has something to kill
		bag:add(worker)
		bag:clean()
		t.expect(order[1] == "fn" and order[2] == "inst" and order[3] == "conn")
		t.expect(coroutine.status(worker) == "dead", "the thread is cancelled")
		bag:clean()
		t.expect(again == 1, "the bag is spent after clean")
	end)

	t.test("connect() bags the handle; clean drops the handler", function()
		local handlers = {}
		local signal = {
			Connect = function(_, fn)
				table.insert(handlers, fn)
				return {
					Disconnect = function()
						table.remove(handlers)
					end,
				}
			end,
		}
		local bag = Cleanup.new()
		bag:connect(signal, function() end)
		t.expect(#handlers == 1)
		bag:clean()
		t.expect(#handlers == 0, "the connection is disconnected")
	end)

	t.test("adding during clean errors", function()
		local bag, inside = Cleanup.new(), nil
		bag:add(function()
			inside = pcall(bag.add, bag, function() end)
		end)
		bag:clean()
		t.expect(inside == false, "add() during clean errors")
	end)
end
