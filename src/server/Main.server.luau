-- Abuela's Kitchen: server entry point. Loads every service in a fixed order,
-- then wires player join/leave.
local Players = game:GetService("Players")

local servicesFolder = script.Parent:WaitForChild("Services")
local ORDER = {
	"Net", "DataService", "NPC", "ProgressionService", "RestaurantService", "EconomyService",
	"CookingService", "CustomerService", "MultiplayerService", "AbuelaService", "PetService",
}

local S = {}
for _, name in ipairs(ORDER) do
	S[name] = require(servicesFolder:WaitForChild(name))
end
for _, name in ipairs(ORDER) do
	if S[name].Init then
		S[name].Init(S)
	end
end
for _, name in ipairs(ORDER) do
	if S[name].Start then
		task.spawn(S[name].Start)
	end
end

local function onCharacter(player, char)
	local hum = char:WaitForChild("Humanoid", 10)
	char:WaitForChild("HumanoidRootPart", 10)
	task.wait(0.1)
	local plot = S.RestaurantService.GetOwnedPlot(player)
	if plot then
		S.RestaurantService.TeleportToPlot(player, plot)
	end
	S.RestaurantService.ApplyApron(player)
	S.PetService.Apply(player)
	if hum then
		hum.Died:Connect(function()
			S.CookingService.OnDeath(player)
		end)
	end
end

local function onPlayerAdded(player)
	S.DataService.Load(player)
	if not player.Parent then
		S.DataService.Release(player)
		return
	end
	S.ProgressionService.Setup(player)
	S.RestaurantService.Claim(player)
	S.AbuelaService.UpdateObjective(player)
	player.CharacterAdded:Connect(function(c)
		onCharacter(player, c)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
	player:SetAttribute("Loaded", true)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, p)
end

Players.PlayerRemoving:Connect(function(player)
	S.CookingService.OnPlayerRemoving(player)
	S.MultiplayerService.OnPlayerRemoving(player)
	S.AbuelaService.OnPlayerRemoving(player)
	S.EconomyService.OnPlayerRemoving(player)
	S.PetService.OnPlayerRemoving(player)
	S.RestaurantService.Release(player)
	S.DataService.Release(player)
end)
