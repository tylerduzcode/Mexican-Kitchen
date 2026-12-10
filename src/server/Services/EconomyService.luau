-- EconomyService: customer payouts, the Tienda (upgrades, pets, metas, wearables),
-- the tip jar, and "what can I buy next?" for the HUD and objective.
-- All prices and rewards are decided here on the server.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("AbuelaShared"):WaitForChild("Config"))

local E = {}
local S
local lastBuy = {}
local seenAffordable = {} -- player -> { [itemId] = true } (told once per session)

-- Wearables beyond aprons: hats and jerseys share one buy/equip flow.
local WARDROBE = {
	Hat = { List = "Hats", ById = "HatById", Owned = "hats", Field = "hat", Apply = "ApplyHat", OffText = "Hat off." },
	Jersey = { List = "Jerseys", ById = "JerseyById", Owned = "jerseys", Field = "jersey", Apply = "ApplyJersey", OffText = "Jersey off." },
}

----------------------------------------------------------------------
-- Rules shared by the shop, the HUD badge and the objective
----------------------------------------------------------------------
-- Why an upgrade can't be bought yet (nil = it can, given the coins).
function E.UpgradeLock(data, u)
	if data.upgrades[u.Id] then
		return "owned"
	end
	if data.level < u.Level then
		return "Nivel " .. u.Level
	end
	if u.Requires and not data.upgrades[u.Requires] then
		return "Necesitas " .. Config.UpgradeById[u.Requires].Name
	end
	if u.NeedsStand and not data.graduated then
		return "Abre tu puesto"
	end
	return nil
end

function E.PetSlots(data)
	return Config.PetSlots + (data.upgrades.CasitaMascotas and 1 or 0)
end

-- Current value for a meta, and how many tiers can be claimed right now.
function E.MetaValue(data, m)
	if m.Calc == "upgrades" then
		local n = 0
		for _, u in ipairs(Config.Upgrades) do
			if data.upgrades[u.Id] then
				n += 1
			end
		end
		return n
	elseif m.Calc == "pets" then
		local n = 0
		for _, p in ipairs(Config.Pets) do
			if data.pets[p.Id] then
				n += 1
			end
		end
		return n
	elseif m.Calc == "level" then
		return data.level
	end
	return data.stats[m.Stat] or 0
end

local function metaClaimable(data, m)
	local done = data.metas[m.Id] or 0
	local goal = m.Goals[done + 1]
	return goal ~= nil and E.MetaValue(data, m) >= goal
end

-- Everything buyable right now (unlocked and not owned), cheapest first.
local function buyables(data)
	local out = {}
	for _, u in ipairs(Config.Upgrades) do
		if not E.UpgradeLock(data, u) then
			table.insert(out, { Id = u.Id, Name = u.Name, Cost = u.Cost })
		end
	end
	for _, p in ipairs(Config.Pets) do
		if not data.pets[p.Id] and data.level >= p.Level then
			table.insert(out, { Id = p.Id, Name = p.Name, Cost = p.Cost })
		end
	end
	table.sort(out, function(a, b)
		return a.Cost < b.Cost
	end)
	return out
end

-- Badge counts for the HUD Tienda button; tells the player once when something new
-- becomes affordable, so every earned coin points at the next purchase.
function E.RefreshReady(player, data)
	local afford, fresh = 0, {}
	local seen = seenAffordable[player]
	if not seen then
		seen = {}
		seenAffordable[player] = seen
	end
	for _, it in ipairs(buyables(data)) do
		if data.coins >= it.Cost then
			afford += 1
			if not seen[it.Id] then
				seen[it.Id] = true
				table.insert(fresh, it)
			end
		end
	end
	local metas = 0
	for _, m in ipairs(Config.Metas) do
		if metaClaimable(data, m) then
			metas += 1
		end
	end
	player:SetAttribute("ShopReady", afford)
	player:SetAttribute("MetasReady", metas)
	if #fresh > 0 and data.met then
		local text = ("🛒 You can buy %s!"):format(fresh[1].Name)
		if #fresh > 1 then
			text ..= (" (+%d more)"):format(#fresh - 1)
		end
		S.Net.Notify(player, text .. " Open the Tienda.", "unlock")
	end
end

-- Objective text once Abuela's lessons are done: always point at the next thing.
function E.NextGoalText(data)
	local list = buyables(data)
	local cheapest = list[1]
	if cheapest and data.coins >= cheapest.Cost then
		return ("You can buy %s! Tap 🛒 Tienda (%d 💰)"):format(cheapest.Name, cheapest.Cost)
	end
	for _, m in ipairs(Config.Metas) do
		if metaClaimable(data, m) then
			return ("Meta complete: %s! Claim it in the 🛒 Tienda"):format(m.Name)
		end
	end
	if cheapest then
		return ("Serve customers! %d more 💰 for %s"):format(cheapest.Cost - data.coins, cheapest.Name)
	end
	local nextLevel
	for _, u in ipairs(Config.Upgrades) do
		if not data.upgrades[u.Id] and u.Level > data.level and (not nextLevel or u.Level < nextLevel.Level) then
			nextLevel = u
		end
	end
	for _, p in ipairs(Config.Pets) do
		if not data.pets[p.Id] and p.Level > data.level and (not nextLevel or p.Level < nextLevel.Level) then
			nextLevel = p
		end
	end
	if nextLevel then
		return ("Serve customers! Reach Level %d to unlock %s"):format(nextLevel.Level, nextLevel.Name)
	end
	return "Your kitchen is complete. ¡Eres leyenda! Keep serving 🌮"
end

----------------------------------------------------------------------
-- Tip jar (Alcancía): fills while someone works the kitchen, owner collects
----------------------------------------------------------------------
local function jarStats(data)
	if data.upgrades.AlcanciaGrande then
		return Config.TipJar.BigRate, Config.TipJar.BigCap
	elseif data.upgrades.Alcancia then
		return Config.TipJar.Rate, Config.TipJar.Cap
	end
	return 0, 0
end

local function updateJarVisual(plot)
	local tj = plot.Model:FindFirstChild("TipJar")
	local jar = tj and tj:FindFirstChild("Jar")
	if not jar then
		return
	end
	local data = plot.Owner and S.DataService.Get(plot.Owner)
	local _, cap = jarStats(data or { upgrades = {} })
	local amount = math.floor(plot.Jar)
	local text = jar:FindFirstChild("JarLabel") and jar.JarLabel:FindFirstChild("Text")
	if text then
		text.Text = amount >= cap and cap > 0 and ("🫙 %d 💰 ¡LLENA!"):format(amount) or ("🫙 %d 💰"):format(amount)
	end
	local coins = tj:FindFirstChild("Coins")
	if coins then
		local frac = cap > 0 and math.clamp(plot.Jar / cap, 0, 1) or 0
		local h = 0.1 + 1.0 * frac
		coins.Size = Vector3.new(h, coins.Size.Y, coins.Size.Z) -- cylinder: X is its height
		coins.CFrame = jar.CFrame * CFrame.new(-0.6 + h / 2, 0, 0) -- jar's X axis points up
	end
end

local function collectJar(player, plot)
	if plot.Owner ~= player then
		S.Net.Notify(player, "Only this kitchen's owner can empty the tip jar.", "warn")
		return
	end
	local data = S.DataService.Get(player)
	local amount = math.floor(plot.Jar)
	if not data or amount <= 0 then
		S.Net.Notify(player, "The jar is empty. Keep cooking and it fills up!", "info")
		return
	end
	plot.Jar -= amount
	data.stats.jar += amount
	S.ProgressionService.AddCoins(player, amount)
	S.Net.Fire("Effect", player, "Bonus", { Coins = amount, XP = 0, Text = "Alcancía" })
	updateJarVisual(plot)
end

function E.TickJars(dt)
	for _, plot in pairs(S.RestaurantService.Plots) do
		local data = plot.Owner and S.DataService.Get(plot.Owner)
		if data and S.RestaurantService.IsUnlocked(plot, "Stand+Alcancia") then
			local rate, cap = jarStats(data)
			local working = false
			for _, p in ipairs(S.CustomerService.Staff(plot)) do
				if S.RestaurantService.IsNearPlot(p, plot, 60) then
					working = true
					break
				end
			end
			if working and plot.Jar < cap then
				local before = math.floor(plot.Jar)
				plot.Jar = math.min(cap, plot.Jar + rate * dt / 60)
				if math.floor(plot.Jar) ~= before then
					updateJarVisual(plot)
				end
			end
		end
	end
end

----------------------------------------------------------------------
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
	-- The HUD Tienda button: open your own kitchen's shop from anywhere.
	S.Net.Get("RequestShop").OnServerEvent:Connect(function(player)
		if not S.RestaurantService.GetOwnedPlot(player) then
			S.Net.Notify(player, "You need your own kitchen to use the Tienda.", "warn")
			return
		end
		local data = E.GetShopData(player)
		if data then
			S.Net.Fire("OpenShop", player, data)
		end
	end)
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
		local tj = plot.Model:FindFirstChild("TipJar")
		local jarPrompt = tj and tj:FindFirstChild("JarPrompt", true)
		if jarPrompt then
			jarPrompt.Triggered:Connect(function(player)
				collectJar(player, plot)
			end)
		end
		updateJarVisual(plot)
	end
end

function E.Start()
	local last = os.clock()
	while true do
		task.wait(1)
		local now = os.clock()
		local ok, err = pcall(E.TickJars, now - last)
		if not ok then
			warn("[EconomyService] " .. tostring(err))
		end
		last = now
	end
end

-- rewardMult: the cooking mode's bonus (Mastery.Modes[].Reward; 1 for Beginner)
function E.Reward(player, plot, recipeId, quality, patienceFrac, customerType, rewardMult)
	local r = Config.Recipes[recipeId]
	local ctype = Config.CustomerTypes[customerType] or { TipMult = 1 }
	local pets = S.PetService.Bonus(player)
	local coins = r.Coins * (0.6 + 0.8 * quality / 100) * S.RestaurantService.IncomeMultiplier(plot) * (rewardMult or 1)
		* (ctype.PayMult or 1) * (1 + pets.Coins)
	if customerType == "Critic" then
		coins *= (quality >= 80) and 2 or 0.6
	end
	local tip = 0
	if quality >= 70 then
		tip = r.Coins * 0.5 * math.clamp(patienceFrac, 0, 1) * (ctype.TipMult or 1) * (1 + S.RestaurantService.TipBonus(plot) + pets.Tips)
	end
	local coop = plot.Owner ~= nil and plot.Owner ~= player
	if coop then
		tip *= 1 + Config.CoopTipBonus
	end
	coins = math.floor(coins + 0.5)
	tip = math.floor(tip + 0.5)
	local xp = math.floor(r.XP * (0.5 + quality / 100) * (1 + pets.XP) + 0.5)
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
	local ups, aprons, pets, metas = {}, {}, {}, {}
	for _, u in ipairs(Config.Upgrades) do
		local lock = E.UpgradeLock(data, u)
		table.insert(ups, {
			Id = u.Id, Name = u.Name, Desc = u.Desc, Cost = u.Cost, Level = u.Level, Category = u.Category,
			Owned = lock == "owned", Lock = lock ~= "owned" and lock or nil,
		})
	end
	for _, a in ipairs(Config.Aprons) do
		table.insert(aprons, {
			Id = a.Id, Name = a.Name, Color = a.Color, Cost = a.Cost, Level = a.Level,
			Owned = data.aprons[a.Id] == true, Equipped = data.apron == a.Id,
		})
	end
	for _, p in ipairs(Config.Pets) do
		table.insert(pets, {
			Id = p.Id, Name = p.Name, Desc = p.Desc, Color = p.Color, Cost = p.Cost, Level = p.Level,
			Owned = data.pets[p.Id] == true, Equipped = table.find(data.petsOn, p.Id) ~= nil,
		})
	end
	for _, m in ipairs(Config.Metas) do
		local done = data.metas[m.Id] or 0
		table.insert(metas, {
			Id = m.Id, Name = m.Name, Desc = m.Desc, Value = E.MetaValue(data, m), Tier = done, Tiers = #m.Goals,
			Goal = m.Goals[done + 1], Reward = m.Rewards[done + 1], Claimable = metaClaimable(data, m),
		})
	end
	return {
		Coins = data.coins, Level = data.level, Upgrades = ups, Categories = Config.UpgradeCategories,
		Aprons = aprons, Hats = wardrobe(WARDROBE.Hat), Jerseys = wardrobe(WARDROBE.Jersey),
		Pets = pets, PetSlots = E.PetSlots(data), PetsOn = #data.petsOn, Metas = metas,
	}
end

function E.Buy(player, kind, id)
	if type(kind) ~= "string" or type(id) ~= "string" then
		return false, "That item doesn't exist."
	end
	local data = S.DataService.Get(player)
	if not data then
		return false, "Still loading your kitchen..."
	end
	local ok, msg = E.BuyInner(player, data, kind, id)
	S.ProgressionService.Refresh(player)
	S.AbuelaService.UpdateObjective(player)
	return ok, msg
end

function E.BuyInner(player, data, kind, id)
	if kind == "Upgrade" then
		local u = Config.UpgradeById[id]
		if not u then
			return false, "That item doesn't exist."
		end
		local lock = E.UpgradeLock(data, u)
		if lock == "owned" then
			return false, "You already own that."
		elseif lock then
			return false, "Not yet: " .. lock .. "."
		end
		if not S.ProgressionService.TrySpend(player, u.Cost) then
			return false, "Not enough coins yet."
		end
		data.upgrades[id] = true
		local plot = S.RestaurantService.GetOwnedPlot(player)
		if plot then
			S.RestaurantService.ApplyUnlocks(plot)
		end
		if id == "CasitaMascotas" then
			S.PetService.Apply(player)
		end
		return true, "¡Listo! You bought " .. u.Name .. "."
	elseif kind == "Pet" then
		local p = Config.PetById[id]
		if not p then
			return false, "That pet doesn't exist."
		end
		if not data.pets[id] then
			if data.level < p.Level then
				return false, "Reach level " .. p.Level .. " first."
			end
			if not S.ProgressionService.TrySpend(player, p.Cost) then
				return false, "Not enough coins yet."
			end
			data.pets[id] = true
			S.PetService.Equip(player, id)
			return true, ("¡Bienvenido! %s is following you now."):format(p.Name)
		end
		-- owned: toggle following
		if table.find(data.petsOn, id) then
			S.PetService.Unequip(player, id)
			return true, p.Name .. " is resting at home."
		end
		S.PetService.Equip(player, id)
		return true, p.Name .. " is following you now."
	elseif kind == "Meta" then
		local m = Config.MetaById[id]
		if not m then
			return false, "That goal doesn't exist."
		end
		if not metaClaimable(data, m) then
			return false, "Not done yet. ¡Ánimo!"
		end
		local tier = (data.metas[id] or 0) + 1
		data.metas[id] = tier
		local reward = m.Rewards[tier]
		S.ProgressionService.AddCoins(player, reward)
		S.Net.Fire("Effect", player, "Bonus", { Coins = reward, XP = 0, Text = m.Name })
		return true, ("Meta complete: %s! +%d 💰"):format(m.Name, reward)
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
	seenAffordable[player] = nil
end

return E
