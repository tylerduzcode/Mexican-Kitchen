-- CustomerService: customers arrive, order, wait (patience) and pay when served.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("AbuelaShared")
local Config = require(Shared:WaitForChild("Config"))
local Quality = require(Shared:WaitForChild("Cooking"):WaitForChild("Quality"))

local CS = {}
local S
local rng = Random.new()
local nextId = 0

local GREEN = Color3.fromRGB(46, 160, 90)
local YELLOW = Color3.fromRGB(245, 190, 50)
local RED = Color3.fromRGB(214, 69, 65)
local INK = Color3.fromRGB(64, 38, 28)

local function pick(t)
	return t[rng:NextInteger(1, #t)]
end

local function itemText(item)
	local r = Config.Recipes[item.Recipe]
	local s = r.Icon .. " " .. r.Name
	local names = {}
	for _, k in ipairs(item.PickList) do
		table.insert(names, Config.Toppings[k].Name)
	end
	for _, k in ipairs(item.Removed) do
		table.insert(names, "sin " .. Config.Toppings[k].Name:lower())
	end
	if #names > 0 then
		s ..= " (" .. table.concat(names, ", ") .. ")"
	end
	return s
end

-- One ordered item, built from the recipe's Order rules (Recipes.luau). The customer
-- decides the variant and any "sin ..." requests; the recipe only says what's possible.
local function makeItem(recipeId, variantName)
	local o = Config.Recipes[recipeId].Order
	local v = o.Variants[variantName or ""] or o.Variants[o.Default]
	local list, set = {}, {}
	local function add(k)
		if not set[k] then
			set[k] = true
			table.insert(list, k)
		end
	end
	for _, k in ipairs(v.Base or {}) do
		add(k)
	end
	for _, group in ipairs(v.Choice or {}) do
		add(pick(group))
	end
	for _, opt in ipairs(v.Optional or {}) do
		if not set[opt[1]] and rng:NextNumber() < opt[2] then
			add(opt[1])
		end
	end
	local removed = {}
	if Config.CustomerRemoveChance > 0 then
		for _, k in ipairs(v.Removable or {}) do
			if set[k] and rng:NextNumber() < Config.CustomerRemoveChance then
				set[k] = nil
				table.remove(list, table.find(list, k))
				table.insert(removed, k)
			end
		end
	end
	return { Recipe = recipeId, PickList = list, Picks = set, Removed = removed, Done = false }
end

local function generateOrder(data, ctype, american)
	local mains, drinks, texMex = {}, {}, {}
	for _, id in ipairs(Config.RecipeOrder) do
		local r = Config.Recipes[id]
		if r.Order.Variants.TexMex then
			table.insert(texMex, id) -- visiting Americans order the Tex-Mex version
		end
		if data.recipes[id] then
			table.insert(r.Station == "Drinks" and drinks or mains, id)
		end
	end
	if #mains == 0 then
		mains = { "Taco" }
	end
	local function main()
		if american and #texMex > 0 then
			return makeItem(pick(texMex), "TexMex")
		end
		return makeItem(pick(mains))
	end
	local items = { main() }
	local def = Config.CustomerTypes[ctype]
	if def and def.Items then
		-- a family: one drink if you make drinks, the rest mains
		for i = 2, def.Items do
			if i == def.Items and #drinks > 0 then
				table.insert(items, makeItem(pick(drinks)))
			else
				table.insert(items, main())
			end
		end
	elseif ctype ~= "Critic" and rng:NextNumber() < 0.45 then
		if #drinks > 0 and rng:NextNumber() < 0.65 then
			table.insert(items, makeItem(pick(drinks)))
		else
			table.insert(items, main())
		end
	end
	return items
end

-- Customer types this kitchen can get: by level, and some need an upgrade (Requires).
local function chooseType(data)
	local total, options = 0, {}
	for id, def in pairs(Config.CustomerTypes) do
		if def.Weight > 0 and data.level >= def.MinLevel and (not def.Requires or data.upgrades[def.Requires]) then
			total += def.Weight
			table.insert(options, { id, def.Weight })
		end
	end
	local roll = rng:NextNumber() * total
	for _, o in ipairs(options) do
		roll -= o[2]
		if roll <= 0 then
			return o[1]
		end
	end
	return "Regular"
end

local function activeSpots(plot)
	local out = {}
	for _, s in ipairs(plot.Model.Spots:GetChildren()) do
		if s:GetAttribute("RequiresUnlock") == nil or s:GetAttribute("Unlocked") == true then
			table.insert(out, s)
		end
	end
	return out
end

local function freeSpot(plot)
	local taken = {}
	for _, c in ipairs(plot.Customers) do
		if c.Spot then
			taken[c.Spot] = true
		end
	end
	local free = {}
	for _, s in ipairs(activeSpots(plot)) do
		if not taken[s] then
			table.insert(free, s)
		end
	end
	return #free > 0 and pick(free) or nil
end

local function say(c, text, duration)
	if not c.Gui then
		return
	end
	c.Gui.Speech.Text = text
	c.SpeechToken = (c.SpeechToken or 0) + 1
	local token = c.SpeechToken
	task.delay(duration or 4, function()
		if c.Gui and c.SpeechToken == token then
			c.Gui.Speech.Text = ""
		end
	end)
end

local function refreshOrder(c)
	if not c.Gui then
		return
	end
	local lines = {}
	for _, it in ipairs(c.Items) do
		local t = itemText(it)
		if it.Done then
			t = "✅ <s>" .. t .. "</s>"
		end
		table.insert(lines, t)
	end
	c.Gui.Order.Text = table.concat(lines, "\n")
end

local function newLabel(parent, props)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.TextColor3 = INK
	for k, v in pairs(props) do
		l[k] = v
	end
	l.Parent = parent
	return l
end

local function buildGui(c, model)
	local head = model:FindFirstChild("Head") or model.PrimaryPart
	local def = Config.CustomerTypes[c.Type]
	local extra = math.max(0, #c.Items - 2) * 30 -- room for bigger (family) orders
	local bb = Instance.new("BillboardGui")
	bb.Name = "OrderGui"
	bb.Size = UDim2.fromOffset(250, 130 + extra)
	bb.StudsOffset = Vector3.new(0, 3.6, 0)
	bb.MaxDistance = 75
	bb.LightInfluence = 0
	bb.Adornee = head
	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(1, 0, 0, 100 + extra)
	frame.BackgroundColor3 = Color3.fromRGB(255, 248, 235)
	frame.BackgroundTransparency = 0.05
	frame.Parent = bb
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = INK
	stroke.Parent = frame
	local label = def and def.Label or ""
	newLabel(frame, {
		Position = UDim2.fromOffset(8, 4), Size = UDim2.new(1, -16, 0, 20), Font = Enum.Font.FredokaOne, TextSize = 17,
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
		Text = c.Name .. (label ~= "" and ("  ·  " .. label) or ""),
	})
	local order = newLabel(frame, {
		Position = UDim2.fromOffset(8, 25), Size = UDim2.new(1, -16, 0, 56 + extra), Font = Enum.Font.GothamBold, TextSize = 13,
		TextWrapped = true, RichText = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
	})
	local bar = Instance.new("Frame")
	bar.Position = UDim2.new(0, 8, 1, -14)
	bar.Size = UDim2.new(1, -16, 0, 8)
	bar.BackgroundColor3 = Color3.fromRGB(225, 210, 190)
	bar.Parent = frame
	Instance.new("UICorner").Parent = bar
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = GREEN
	fill.Parent = bar
	Instance.new("UICorner").Parent = fill
	local speech = newLabel(bb, {
		Position = UDim2.fromOffset(0, 104 + extra), Size = UDim2.new(1, 0, 0, 24), Font = Enum.Font.FredokaOne, TextSize = 17,
		TextColor3 = Color3.new(1, 1, 1), TextStrokeTransparency = 0.2, TextWrapped = true, Text = "",
	})
	bb.Parent = head
	c.Gui = { Root = bb, Order = order, Bar = bar, Fill = fill, Speech = speech }
	refreshOrder(c)
end

function CS.Init(registry)
	S = registry
end

function CS.Staff(plot)
	local list = {}
	if plot.Owner then
		table.insert(list, plot.Owner)
	end
	for p in pairs(plot.Crew) do
		table.insert(list, p)
	end
	return list
end

function CS.GetOpenOrders(plot)
	local out = {}
	for _, c in ipairs(plot.Customers) do
		if not c.Left then
			for _, it in ipairs(c.Items) do
				if not it.Done then
					table.insert(out, { Recipe = it.Recipe, Text = c.Name .. ": " .. itemText(it) })
				end
			end
		end
	end
	return out
end

function CS.SpawnCustomer(plot, opts)
	local spot = freeSpot(plot)
	local data = plot.Owner and S.DataService.Get(plot.Owner)
	if not spot or not data then
		return nil
	end
	nextId += 1
	local ctype = opts.Type or "Regular"
	local def = Config.CustomerTypes[ctype]
	local patience = def.Patience * (1 + S.RestaurantService.PatienceBonus(plot))
	opts.American = opts.American or def.American == true
	local c = {
		Id = nextId,
		Plot = plot,
		Spot = spot,
		Type = ctype,
		Name = opts.American and pick(Config.AmericanNames) or pick(Config.CustomerNames),
		Items = generateOrder(data, ctype, opts.American),
		MaxPatience = patience,
		Patience = patience,
		Arrived = false,
	}
	table.insert(plot.Customers, c)
	task.spawn(function()
		local model = S.NPC.Create({
			Name = "Customer_" .. c.Id,
			Skin = pick(Config.Skin),
			Shirt = pick(Config.Shirts),
			Pants = pick(Config.Pants),
			Hair = pick(Config.Hair),
			Bun = rng:NextNumber() < 0.35,
		})
		if c.Left then
			model:Destroy()
			return
		end
		c.Model = model
		local gate = plot.Model.Gate.CFrame
		S.NPC.PlaceAt(model, gate * CFrame.new(0, -3, -3))
		model.Parent = plot.Model.Customers
		buildGui(c, model)
		S.NPC.WalkTo(model, gate * CFrame.new(0, -3, 4), 10)
		if c.Left then
			return
		end
		S.NPC.WalkTo(model, spot.CFrame, 10)
		if c.Left then
			return
		end
		c.Arrived = true
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Serve"
		prompt.ObjectText = c.Name
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt.HoldDuration = 0
		prompt.Parent = model.PrimaryPart
		prompt.Triggered:Connect(function(p)
			CS.Serve(p, c)
		end)
		c.Prompt = prompt
		say(c, pick(Config.Lines.Arrive), 3.5)
	end)
	return c
end

function CS.Serve(player, c)
	if c.Left or not c.Arrived or c.Satisfied then
		return
	end
	local plot = c.Plot
	if not S.RestaurantService.CanWork(player, plot) then
		S.Net.Notify(player, "Ask to help at this kitchen's gate first, then you can serve here.", "warn")
		return
	end
	local dish = S.CookingService.GetHand(player)
	if not dish then
		S.Net.Notify(player, "Your hands are empty! Cook something first. 🍳", "warn")
		return
	end
	if dish.Kitchen ~= plot then
		S.Net.Notify(player, "That dish belongs to another kitchen. Serve it there!", "warn")
		return
	end
	if not dish.Done then
		S.Net.Notify(player, "That dish isn't finished yet! Take it to the next station.", "warn")
		return
	end
	if dish.Ruined then
		S.Net.Notify(player, "That one's ruined, mijo. Toss it and make a new one. 🗑️", "warn")
		return
	end
	local bestIdx, bestScore = nil, -1
	for i, it in ipairs(c.Items) do
		if not it.Done and it.Recipe == dish.Recipe then
			local sc = Quality.PickScore(it, dish.Picks)
			if sc > bestScore then
				bestIdx, bestScore = i, sc
			end
		end
	end
	if not bestIdx then
		say(c, "¿Eso? I didn't order that!", 3)
		S.Net.Notify(player, ("%s didn't order %s. Check the bubble over their head!"):format(c.Name, Config.Recipes[dish.Recipe].Name), "warn")
		return
	end
	S.CookingService.TakeHand(player)
	local item = c.Items[bestIdx]
	item.Done = true
	local quality = Quality.ServedQuality(dish.Quality, item, bestScore)
	local patFrac = math.clamp(c.Patience / c.MaxPatience, 0, 1)
	S.EconomyService.Reward(player, plot, item.Recipe, quality, patFrac, c.Type, dish.RewardMult)
	local pdata = S.DataService.Get(player)
	if pdata then
		pdata.stats.served += 1
		if c.Type == "Critic" and quality >= 80 then
			pdata.stats.critics += 1
		end
	end
	if c.Type == "Critic" then
		say(c, quality >= 80 and pick(Config.Lines.CriticGood) or pick(Config.Lines.CriticBad), 5)
	elseif quality >= 80 then
		say(c, pick(Config.Lines.Happy))
	elseif quality >= 55 then
		say(c, pick(Config.Lines.Ok))
	else
		say(c, pick(Config.Lines.Bad))
	end
	if #item.PickList > 0 and bestScore < 60 then
		S.Net.Notify(player, "The toppings didn't match the order. Read the bubble before you cook!", "warn")
	end
	refreshOrder(c)
	for _, it in ipairs(c.Items) do
		if not it.Done then
			return
		end
	end
	if c.Type == "Family" and pdata then
		pdata.stats.families += 1
		S.Net.Notify(player, "¡La familia está feliz! 👨‍👩‍👧", "success")
	end
	S.ProgressionService.Refresh(player)
	c.Satisfied = true
	if c.Gui then
		c.Gui.Bar.Visible = false
	end
	task.delay(1.5, function()
		CS.Leave(c, true)
	end)
end

function CS.Leave(c, happy)
	if c.Left then
		return
	end
	c.Left = true
	local plot = c.Plot
	local idx = table.find(plot.Customers, c)
	if idx then
		table.remove(plot.Customers, idx)
	end
	c.Spot = nil
	if c.Prompt then
		c.Prompt:Destroy()
		c.Prompt = nil
	end
	if not happy then
		say(c, pick(Config.Lines.Leave), 3)
		for _, p in ipairs(CS.Staff(plot)) do
			S.Net.Notify(p, ("%s left without eating. 😢 Serve faster next time!"):format(c.Name), "warn")
		end
	end
	local model = c.Model
	if model then
		task.spawn(function()
			task.wait(happy and 0.3 or 1.2)
			local gate = plot.Model.Gate.CFrame
			if model.Parent then
				S.NPC.WalkTo(model, gate * CFrame.new(0, -3, 4), 11)
			end
			if model.Parent then
				S.NPC.WalkTo(model, gate * CFrame.new(0, -3, -6), 11)
			end
			model:Destroy()
		end)
	end
end

function CS.ClearPlot(plot)
	for _, c in ipairs(plot.Customers) do
		c.Left = true
		if c.Model then
			c.Model:Destroy()
		end
	end
	table.clear(plot.Customers)
end

function CS.TickPlot(plot, now, dt)
	local owner = plot.Owner
	local data = S.DataService.Get(owner)
	if not data then
		return
	end
	local staffed = false
	for _, p in ipairs(CS.Staff(plot)) do
		if S.RestaurantService.IsNearPlot(p, plot, 60) then
			staffed = true
			break
		end
	end
	local paused = not staffed or S.AbuelaService.GetChallenge(owner) ~= nil
	if not paused then
		for _, c in ipairs(table.clone(plot.Customers)) do
			if c.Arrived and not c.Left and not c.Satisfied then
				c.Patience -= dt
				local f = math.clamp(c.Patience / c.MaxPatience, 0, 1)
				if c.Gui then
					c.Gui.Fill.Size = UDim2.fromScale(f, 1)
					c.Gui.Fill.BackgroundColor3 = f > 0.5 and GREEN or (f > 0.25 and YELLOW or RED)
				end
				if c.Type == "Impatient" and f < 0.5 and not c.Complained then
					c.Complained = true
					say(c, pick(Config.Lines.Impatient), 4)
				end
				if c.Patience <= 0 then
					CS.Leave(c, false)
				end
			end
		end
	end
	-- Customers only come once you've graduated and opened your stand.
	if paused or now < plot.NextSpawn or not S.RestaurantService.IsUnlocked(plot, "Stand") then
		return
	end
	plot.NextSpawn = now + rng:NextNumber(Config.SpawnMin, Config.SpawnMax) * S.RestaurantService.SpawnMultiplier(plot)
	local ctype = chooseType(data)
	CS.SpawnCustomer(plot, { Type = ctype, American = ctype == "Regular" and rng:NextNumber() < 0.15 })
end

function CS.Start()
	local last = os.clock()
	while true do
		task.wait(0.5)
		local now = os.clock()
		local dt = now - last
		last = now
		for _, plot in pairs(S.RestaurantService.Plots) do
			if plot.Owner then
				local ok, err = pcall(CS.TickPlot, plot, now, dt)
				if not ok then
					warn("[CustomerService] " .. tostring(err))
				end
			end
		end
	end
end

return CS
