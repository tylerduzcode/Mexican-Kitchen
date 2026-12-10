-- ProgressionService: coins, XP, levels and the leaderboard.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("AbuelaShared"):WaitForChild("Config"))

local P = {}
local S

function P.Init(registry)
	S = registry
end

function P.Setup(player)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Parent = ls
	local level = Instance.new("IntValue")
	level.Name = "Level"
	level.Parent = ls
	ls.Parent = player
	P.Refresh(player)
end

function P.Refresh(player)
	local data = S.DataService.Get(player)
	if not data then
		return
	end
	player:SetAttribute("Coins", data.coins)
	player:SetAttribute("XP", data.xp)
	player:SetAttribute("Level", data.level)
	player:SetAttribute("XPNeeded", Config.XPForLevel(data.level))
	local ls = player:FindFirstChild("leaderstats")
	if ls then
		ls.Coins.Value = data.coins
		ls.Level.Value = data.level
	end
	S.EconomyService.RefreshReady(player, data)
	if data.graduated then
		-- the objective points at the next purchase, so it follows your coins
		S.AbuelaService.UpdateObjective(player)
	end
end

function P.AddCoins(player, amount)
	local data = S.DataService.Get(player)
	if not data then
		return
	end
	data.coins += math.max(0, math.floor(amount))
	P.Refresh(player)
end

function P.TrySpend(player, amount)
	local data = S.DataService.Get(player)
	if not data or data.coins < amount then
		return false
	end
	data.coins -= amount
	P.Refresh(player)
	return true
end

function P.AddXP(player, amount)
	local data = S.DataService.Get(player)
	if not data then
		return
	end
	data.xp += math.max(0, math.floor(amount))
	local leveled = false
	while data.level < Config.MaxLevel and data.xp >= Config.XPForLevel(data.level) do
		data.xp -= Config.XPForLevel(data.level)
		data.level += 1
		leveled = true
		S.Net.Fire("Effect", player, "LevelUp", data.level)
		local new = {}
		for _, list in ipairs({ Config.Upgrades, Config.Pets }) do
			for _, it in ipairs(list) do
				if it.Level == data.level then
					table.insert(new, it.Name)
				end
			end
		end
		if #new > 0 then
			S.Net.Notify(player, "New in the Tienda: " .. table.concat(new, ", ") .. "!", "unlock")
		end
	end
	P.Refresh(player)
	if leveled then
		S.AbuelaService.UpdateObjective(player)
	end
end

return P
