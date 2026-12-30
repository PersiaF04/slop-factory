-- Playtest, 12-30: the fixed top-down board shot (#1893's DefenceCamera) made everything
-- tiny and janky. A Critter Defence run plays in the player's own Custom camera: they walk
-- the board and place towers from their own view. No client module makes the camera
-- Scriptable on the defence session, and nothing mounts a defence camera.
local fs = require("@lune/fs")

local CLIENT = "templates/simulator/src/client"

local function files(dir: string, out: { string }): { string }
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			files(path, out)
		elseif name:match("%.luau$") then
			table.insert(out, path)
		end
	end
	return out
end

return function(t)
	t.test("nothing in the client mounts a defence camera", function()
		local view = fs.readFile(`{CLIENT}/DefenceView.luau`)
		t.expect(not view:find("Camera)", 1, true), "DefenceView mounts no camera module")
		for _, path in files(CLIENT, {}) do
			local src = fs.readFile(path)
			t.expect(not src:find("DefenceCamera).mount", 1, true), `{path} mounts DefenceCamera`)
		end
	end)

	t.test("no client module makes the camera Scriptable for the defence session", function()
		t.expect(not fs.isFile(`{CLIENT}/DefenceCamera.luau`), "no DefenceCamera module")
		for _, path in files(CLIENT, {}) do
			local src = fs.readFile(path)
			local scripted = src:find("CameraType.Scriptable", 1, true) ~= nil
				or src:find("BindToRenderStep", 1, true) ~= nil
			local defence = src:find('"defence"', 1, true) ~= nil
				or path:match("/Defence[^/]*$") ~= nil
			t.expect(not (scripted and defence), `{path} drives the camera during a defence run`)
		end
	end)
end
