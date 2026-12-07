--!strict
-- Creates (server) or finds (client) every remote by name, in
-- ReplicatedStorage.Shared.Remotes. Nothing else creates remotes, except the
-- Studio-only "Debug" remote made by DebugService.
local RunService = game:GetService("RunService")

local Net = {}

-- Client -> server, answered with a result table { ok, error?, ... }
Net.FUNCTIONS = {
	"BuyCrate",
	"PlaceItem",
	"StoreItem",
	"SellItem",
	"BuyUpgrade",
	"ActivateLock",
	"Move",
	"BuyTool",
	"UseTool",
}

-- Fire-and-forget events (TutorialStep is client -> server, the rest server -> client)
Net.EVENTS = {
	"TutorialStep",
	"StateSync",
	"StateDelta",
	"Notify",
	"Announce",
	"StealState",
	"IntruderAlert",
	"OfflineEarnings",
	"Moment", -- server -> all clients: big cosmetic moments (deliver, catch, Legendary pull)
	"Replay", -- server -> involved clients: heist replay frames
	"Summary", -- server -> all clients: end-of-night summary
}

Net.DEBUG = "Debug"

local function folder(): Folder
	local shared = script.Parent
	if RunService:IsServer() then
		local existing = shared:FindFirstChild("Remotes")
		if existing and existing:IsA("Folder") then
			return existing
		end
		local created = Instance.new("Folder")
		created.Name = "Remotes"
		created.Parent = shared
		return created
	end
	return shared:WaitForChild("Remotes") :: Folder
end

-- Server only: create every remote. Safe to call twice.
function Net.init()
	assert(RunService:IsServer(), "Net.init is server-only")
	local remotes = folder()
	for _, name in Net.FUNCTIONS do
		if not remotes:FindFirstChild(name) then
			local rf = Instance.new("RemoteFunction")
			rf.Name = name
			rf.Parent = remotes
		end
	end
	for _, name in Net.EVENTS do
		if not remotes:FindFirstChild(name) then
			local re = Instance.new("RemoteEvent")
			re.Name = name
			re.Parent = remotes
		end
	end
end

function Net.createDebug(): RemoteFunction
	assert(RunService:IsServer() and RunService:IsStudio(), "Debug remote is Studio-server-only")
	local rf = Instance.new("RemoteFunction")
	rf.Name = Net.DEBUG
	rf.Parent = folder()
	return rf
end

function Net.rf(name: string): RemoteFunction
	local remotes = folder()
	local inst = if RunService:IsServer() then remotes:FindFirstChild(name) else remotes:WaitForChild(name)
	assert(inst and inst:IsA("RemoteFunction"), "missing RemoteFunction " .. name)
	return inst
end

function Net.re(name: string): RemoteEvent
	local remotes = folder()
	local inst = if RunService:IsServer() then remotes:FindFirstChild(name) else remotes:WaitForChild(name)
	assert(inst and inst:IsA("RemoteEvent"), "missing RemoteEvent " .. name)
	return inst
end

-- Client: the Debug remote exists only in Studio test servers.
function Net.findDebug(timeout: number): RemoteFunction?
	local inst = folder():WaitForChild(Net.DEBUG, timeout)
	if inst and inst:IsA("RemoteFunction") then
		return inst
	end
	return nil
end

return Net
