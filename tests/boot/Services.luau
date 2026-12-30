-- Boot harness, part 4 (#1756): the services' surface @lune/roblox leaves out, as a Studio
-- playtest without API access sees it: data stores deny (ProfileStore runs its mock).
local roblox = require("@lune/roblox") :: any
local serde = require("@lune/serde")
local Signals = require("./Signals")

local Services = {}

local EVENTS = {
	Players = "PlayerAdded PlayerRemoving",
	Player = "CharacterAdded CharacterAppearanceLoaded CharacterRemoving",
	RunService = "Heartbeat PostSimulation PreAnimation PreRender PreSimulation RenderStepped Stepped",
	ProximityPromptService = "PromptButtonHoldBegan PromptButtonHoldEnded PromptHidden PromptShown PromptTriggered",
	MarketplaceService = "PromptGamePassPurchaseFinished PromptProductPurchaseFinished PromptPurchaseFinished",
	ScriptContext = "Error",
	ProximityPrompt = "PromptHidden PromptShown Triggered",
	Humanoid = "Died HealthChanged Running StateChanged",
	BasePart = "TouchEnded Touched",
	RemoteEvent = "OnClientEvent OnServerEvent",
	UnreliableRemoteEvent = "OnClientEvent OnServerEvent",
}
local CALLBACKS = { -- callback properties, kept per instance
	MarketplaceService = "ProcessReceipt",
	RemoteFunction = "OnServerInvoke OnClientInvoke",
	BindableFunction = "OnInvoke",
}
local NOOPS = { -- methods that do nothing here, by class
	RemoteEvent = "FireServer FireClient FireAllClients",
	UnreliableRemoteEvent = "FireServer FireClient FireAllClients",
	DataModel = "BindToClose",
	DataStoreOptions = "SetExperimentalFeatures",
	MarketplaceService = "PromptProductPurchase PromptGamePassPurchase",
	AnalyticsService = "LogCustomEvent LogEconomyEvent LogOnboardingFunnelStepEvent LogFunnelStepEvent LogProgressionEvent",
	Player = "Kick LoadCharacter",
}
-- Methods that only need to answer: "Class.Method" = the value they return.
local ANSWERS = {
	["RunService.IsStudio"] = true, -- so ProfileStore checks access, is denied and runs its mock
	["MarketplaceService.UserOwnsGamePassAsync"] = false,
	["MarketplaceService.GetProductInfo"] = { Name = "Product", PriceInRobux = 10 },
	["PolicyService.GetPolicyInfoForPlayerAsync"] = { AllowedExternalLinkReferences = {} },
	["HttpService.GenerateGUID"] = "00000000-0000-0000-0000-000000000000",
	["Players.GetFriendsAsync"] = {
		IsFinished = true,
		GetCurrentPage = function()
			return {}
		end,
	},
	["Player.GetJoinData"] = {},
	["Player.IsInGroup"] = false,
	["Player.GetRankInGroup"] = 0,
	["Player.GetNetworkPing"] = 0,
}

local function denied()
	error("HTTP 403 (Studio access to API services is off)")
end
local STORE = { GetAsync = denied, SetAsync = denied, UpdateAsync = denied }
STORE.IncrementAsync, STORE.RemoveAsync, STORE.GetSortedAsync = denied, denied, denied

-- Once per process, outside a require (Lune panics on implement* inside one).
local installed = false
function Services.install()
	if installed then
		return
	end
	installed = true
	local method = roblox.implementMethod
	for class, names in EVENTS do
		Signals.events(class, names)
	end
	for class, names in CALLBACKS do
		for _, name in string.split(names, " ") do
			roblox.implementProperty(class, name, function(inst)
				return Signals.get(inst, `fn.{name}`).fn
			end, function(inst, fn)
				Signals.get(inst, `fn.{name}`).fn = fn
			end)
		end
	end
	for class, names in NOOPS do
		for _, name in string.split(names, " ") do
			method(class, name, function() end)
		end
	end
	for key, value in ANSWERS do
		local class, name = string.match(key, "^(%w+)%.(%w+)$")
		method(class, name, function()
			return value
		end)
	end
	for _, name in { "GetDataStore", "GetOrderedDataStore" } do
		method("DataStoreService", name, function()
			return STORE
		end)
	end
	for name, server in { IsServer = true, IsClient = false } do
		method("RunService", name, function(run)
			return (run:GetAttribute("__side") == "server") == server
		end)
	end
	method("Players", "GetPlayers", function(players)
		return players:GetChildren()
	end)
	method("Players", "GetPlayerByUserId", function(players, id)
		return players:FindFirstChild(`Player{id}`) -- join names each player by id
	end)
	for name, mode in { JSONEncode = "encode", JSONDecode = "decode" } do
		method("HttpService", name, function(_, value)
			return serde[mode]("json", value)
		end)
	end
	method("CollectionService", "GetTagged", function(service, tag)
		local found = {}
		for _, inst in service.Parent:GetDescendants() do
			if inst:HasTag(tag) then
				table.insert(found, inst)
			end
		end
		return found
	end)
	for _, name in { "GetInstanceAddedSignal", "GetInstanceRemovedSignal" } do
		method("CollectionService", name, function(service, tag)
			return Signals.get(service, `{name}.{tag}`)
		end)
	end
end

-- The place's facts both sides read, and which side runs next ("server" or "client").
function Services.world(game: any, side: string)
	game.PlaceVersion, game.PlaceId, game.GameId, game.JobId = 1, 1, 1, "boot"
	game.CreatorType, game.CreatorId = roblox.Enum.CreatorType.User, 1
	game:GetService("RunService"):SetAttribute("__side", side)
end

-- A player joins: the server's PlayerAdded handlers run (profile, leaderstats, first sends),
-- and the player is LocalPlayer for a client boot that follows.
function Services.join(game: any): any
	local players = game:GetService("Players")
	local player = roblox.Instance.new("Player")
	player.Name, player.UserId, player.LocaleId = "Player1", 1, "en-us"
	roblox.Instance.new("PlayerGui").Parent = player
	player.Parent = players
	players.LocalPlayer = player
	Signals.get(players, "PlayerAdded"):Fire(player)
	return player
end

return Services
