-- EconomyService: customer payouts and the Tienda (upgrades and aprons).
-- All prices and rewards are decided here on the server.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("AbuelaShared"):WaitForChild("Config"))

local E = {}
local S
local lastBuy = {}

-- Wearables beyond aprons: hats and jerseys share one buy/equip flow.
local WARDROBE = {
	Hat = { List = "Hats", ById = "HatById", Owned = "hats", Field = "hat", Apply = "ApplyHat", OffText = "Hat off." },
	Jersey = { List = "Jerseys", ById = "JerseyById", Owned = "jerseys", Field = "jersey", Apply = "ApplyJersey", OffText = "Jersey off." },
}

local function find(list, id)
	for _, it in ipairs(list) do
		if it.Id == id then
			return it
		end
	end
	return nil
end

function E.Init(registry)
	S = registry
	S.Net.Get("ShopBuy").OnServerInvoke = function(player, kind, id)
		local now = os.clock()
		if lastBuy[player] and now - lastBuy[player] < 0.25 then
			return false, "Slow down!", E.GetShopData(player)
		end
		lastBuy[player] = now
		local ok, msg = E.Buy(player, kind, id)
		return ok, msg, E.GetShopData(player)
	end
	for _, plot in pairs(S.RestaurantService.Plots) do
		local board = plot.Model:FindFirstChild("ShopBoard", true)
		if board then
			local pr = Instance.new("ProximityPrompt")
			pr.ActionText = "Open shop"
			pr.ObjectText = "Tienda"
			pr.MaxActivationDistance = 10
			pr.RequiresLineOfSight = false
			pr.HoldDuration = 0
			pr.Parent = board
			pr.Triggered:Connect(function(player)
				if plot.Owner ~= player then
					S.Net.Notify(player, "Only this kitchen's owner can shop here. Use the Tienda board in your own kitchen!", "warn")
					return
				end
				S.Net.Fire("OpenShop", player, E.GetShopData(player))
			end)
		end
	end
end

-- rewardMult: the cooking mode's bonus (Mastery.Modes[].Reward; 1 for Beginner)
function E.Reward(player, plot, recipeId, quality, patienceFrac, customerType, rewardMult)
	local r = Config.Recipes[recipeId]
	local ctype = Config.CustomerTypes[customerType] or { TipMult = 1 }
	local coins = r.Coins * (0.6 + 0.8 * quality / 100) * S.RestaurantService.IncomeMultiplier(plot) * (rewardMult or 1)
	if customerType == "Critic" then
		coins *= (quality >= 80) and 2 or 0.6
	end
	local tip = 0
	if quality >= 70 then
		tip = r.Coins * 0.5 * math.clamp(patienceFrac, 0, 1) * (ctype.TipMult or 1) * (1 + S.RestaurantService.TipBonus(plot))
	end
	local coop = plot.Owner ~= nil and plot.Owner ~= player
	if coop then
		tip *= 1 + Config.CoopTipBonus
	end
	coins = math.floor(coins + 0.5)
	tip = math.floor(tip + 0.5)
	local xp = math.floor(r.XP * (0.5 + quality / 100) + 0.5)
	S.ProgressionService.AddCoins(player, coins + tip)
	S.ProgressionService.AddXP(player, xp)
	if coop and plot.Owner.Parent then
		local cut = math.max(1, math.floor((coins + tip) * Config.OwnerCut))
		S.ProgressionService.AddCoins(plot.Owner, cut)
		S.Net.Notify(plot.Owner, ("%s served a customer: +%d 💰 for your kitchen"):format(player.DisplayName, cut), "coins")
	end
	S.Net.Fire("Effect", player, "Reward", { Coins = coins, Tip = tip, XP = xp, Quality = quality })
	return coins, tip, xp
end

function E.GetShopData(player)
	local data = S.DataService.Get(player)
	if not data then
		return nil
	end
	local ups, aprons = {}, {}
	local function wardrobe(w)
		local out = {}
		for _, h in ipairs(Config[w.List]) do
			table.insert(out, {
				Id = h.Id, Name = h.Name, Desc = h.Desc, Color = h.Color, Cost = h.Cost, Level = h.Level,
				Owned = data[w.Owned][h.Id] == true, Equipped = data[w.Field] == h.Id,
			})
		end
		return out
	end
	local hats, jerseys = wardrobe(WARDROBE.Hat), wardrobe(WARDROBE.Jersey)
	for _, u in ipairs(Config.Upgrades) do
		table.insert(ups, { Id = u.Id, Name = u.Name, Desc = u.Desc, Cost = u.Cost, Level = u.Level, Owned = data.upgrades[u.Id] == true })
	end
	for _, a in ipairs(Config.Aprons) do
		table.insert(aprons, {
			Id = a.Id, Name = a.Name, Color = a.Color, Cost = a.Cost, Level = a.Level,
			Owned = data.aprons[a.Id] == true, Equipped = data.apron == a.Id,
		})
	end
	return { Coins = data.coins, Level = data.level, Upgrades = ups, Aprons = aprons, Hats = hats, Jerseys = jerseys }
end

function E.Buy(player, kind, id)
	if type(kind) ~= "string" or type(id) ~= "string" then
		return false, "That item doesn't exist."
	end
	local data = S.DataService.Get(player)
	if not data then
		return false, "Still loading your kitchen..."
	end
	if kind == "Upgrade" then
		local u = find(Config.Upgrades, id)
		if not u then
			return false, "That item doesn't exist."
		end
		if data.upgrades[id] then
			return false, "You already own that."
		end
		if data.level < u.Level then
			return false, "Reach level " .. u.Level .. " first."
		end
		if not S.ProgressionService.TrySpend(player, u.Cost) then
			return false, "Not enough coins yet."
		end
		data.upgrades[id] = true
		local plot = S.RestaurantService.GetOwnedPlot(player)
		if plot then
			S.RestaurantService.ApplyUnlocks(plot)
		end
		S.AbuelaService.UpdateObjective(player)
		return true, "¡Listo! You bought " .. u.Name .. "."
	elseif kind == "Apron" then
		local a = Config.ApronById[id]
		if not a then
			return false, "That apron doesn't exist."
		end
		if not data.aprons[id] then
			if data.level < (a.Level or 1) then
				return false, "Reach level " .. a.Level .. " first."
			end
			if not S.ProgressionService.TrySpend(player, a.Cost) then
				return false, "Not enough coins yet."
			end
			data.aprons[id] = true
		end
		data.apron = id
		S.RestaurantService.ApplyApron(player)
		return true, "Now wearing: " .. a.Name
	elseif WARDROBE[kind] then
		local w = WARDROBE[kind]
		local h = Config[w.ById][id]
		if not h then
			return false, "That item doesn't exist."
		end
		if not data[w.Owned][id] then
			if data.level < (h.Level or 1) then
				return false, "Reach level " .. h.Level .. " first."
			end
			if not S.ProgressionService.TrySpend(player, h.Cost) then
				return false, "Not enough coins yet."
			end
			data[w.Owned][id] = true
		end
		data[w.Field] = id
		S.RestaurantService[w.Apply](player)
		return true, id == "None" and w.OffText or ("Now wearing: " .. h.Name)
	end
	return false, "That item doesn't exist."
end

function E.OnPlayerRemoving(player)
	lastBuy[player] = nil
end

return E
