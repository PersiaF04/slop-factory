--!strict
-- One action layer over ContextActionService: every action is bound to a keyboard or mouse
-- input, a gamepad input and an on-screen touch button (which CAS shows on touch devices only).
-- No action may be keyboard-only or hover-only.

export type Spec = {
	title: string, -- label on the touch button
	keyboard: { any }, -- Enum.KeyCode / Enum.UserInputType values for keyboard and mouse
	gamepad: { any }, -- Enum.KeyCode gamepad buttons
	menu: boolean?, -- its touch button is the host's menu icon, so CAS draws none (#722)
}

-- The slice of ContextActionService we use, so Lune specs can pass a fake.
export type Service = {
	BindAction: (any, string, (string, any, any) -> any, boolean, ...any) -> (),
	SetTitle: (any, string, string) -> (),
	UnbindAction: (any, string) -> (),
}

local Actions = {}

function Actions.validate(name: string, spec: Spec): (boolean, string?)
	if type(spec.title) ~= "string" or spec.title == "" then
		return false, `{name}: needs a touch button title`
	end
	if #spec.keyboard == 0 then
		return false, `{name}: needs a keyboard or mouse input`
	end
	if #spec.gamepad == 0 then
		return false, `{name}: needs a gamepad input`
	end
	return true, nil
end

function Actions.inputs(spec: Spec): { any }
	local all = table.clone(spec.keyboard)
	table.move(spec.gamepad, 1, #spec.gamepad, #all + 1, all)
	return all
end

-- Binds `handler(inputState, inputObject)` to every input of the action (the input object
-- tells one key of a multi-key action from another). Errors on an incomplete spec.
function Actions.bind(cas: Service, name: string, spec: Spec, handler: (any, any) -> ())
	local ok, err = Actions.validate(name, spec)
	assert(ok, err)
	cas:BindAction(name, function(_, state, input)
		handler(state, input)
		return nil
	end, not spec.menu, table.unpack(Actions.inputs(spec)))
	cas:SetTitle(name, spec.title)
end

function Actions.unbind(cas: Service, name: string)
	cas:UnbindAction(name)
end

return Actions
