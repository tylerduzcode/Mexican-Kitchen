-- Net: creates the RemoteEvents/RemoteFunctions and wraps common sends.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EVENTS = {
	"Notify", "OpenStation", "CloseStation", "CookCancel", "Discard", "Dialogue", "AbuelaAction",
	"ChallengeUpdate", "OpenShop", "CrewRequest", "CrewAnswer", "LeaveCrew", "Effect", "SetCookMode", "RequestShop",
}
local FUNCTIONS = { "CookAction", "CookStage", "ShopBuy" }

local folder = ReplicatedStorage:FindFirstChild("AbuelaRemotes")
if not folder then
	folder = Instance.new("Folder")
	folder.Name = "AbuelaRemotes"
	folder.Parent = ReplicatedStorage
end
for _, name in ipairs(EVENTS) do
	if not folder:FindFirstChild(name) then
		local r = Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = folder
	end
end
for _, name in ipairs(FUNCTIONS) do
	if not folder:FindFirstChild(name) then
		local r = Instance.new("RemoteFunction")
		r.Name = name
		r.Parent = folder
	end
end

local Net = {}
Net.Folder = folder

function Net.Get(name: string)
	return folder:FindFirstChild(name)
end

function Net.Fire(name: string, player: Player, ...)
	if player and player.Parent then
		folder[name]:FireClient(player, ...)
	end
end

function Net.Notify(player: Player, text: string, kind: string?)
	Net.Fire("Notify", player, text, kind or "info")
end

return Net
