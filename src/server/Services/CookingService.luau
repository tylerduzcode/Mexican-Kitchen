-- CookingService: stations, cooking sessions and the dish you're holding.
-- The client plays the minigames; the server owns the session, validates timing,
-- clamps scores and decides what ends up in your hands.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("AbuelaShared"):WaitForChild("Config"))

local CS = {}
local S
local sessions = {} -- player -> session
local hands = {} -- player -> dish
local busy = {} -- station -> player
local stations = {} -- station part -> { Plot, Type }

local function isStationUnlocked(st)
	local a = st
	while a and a ~= workspace do
		if a:GetAttribute("RequiresUnlock") then
			return a:GetAttribute("Unlocked") == true
		end
		a = a.Parent
	end
	return true
end

-- Which recipes the kitchen owner may cook right now, and whether it's practice.
function CS.RecipeAccess(ownerData, recipeId)
	if ownerData.recipes[recipeId] then
		return true, false
	end
	local lesson = Config.Lessons[ownerData.tutorial]
	if lesson and lesson.Recipe == recipeId then
		return true, ownerData.lessonPhase == "practice"
	end
	return false, false
end

local function computeSteps(recipeId, ownerData, practice)
	local r = Config.Recipes[recipeId]
	local out, auto = {}, 0
	for _, st in ipairs(r.Steps) do
		local s = table.clone(st)
		if s.Kind == "Timing" and ownerData.upgrades.BetterGrill then
			s.Width *= 1.4
			s.Speed *= 0.85
		end
		if s.Kind == "Pour" and ownerData.upgrades.Vitrolero then
			s.Width *= 1.6
			s.Rate *= 1.3
		end
		if practice and s.Width then
			s.Width *= Config.PracticeWidthBonus
		end
		if s.Id == "Tortilla" and ownerData.upgrades.TortillaPress then
			auto += 1
		else
			table.insert(out, s)
		end
	end
	return out, auto
end

local function dishModel(recipeId)
	local m = Instance.new("Model")
	m.Name = "HeldDish"
	local up = CFrame.Angles(0, 0, math.rad(90))
	local function p(size, cf, color, shape)
		local part = Instance.new("Part")
		part.Size = size
		part.CFrame = cf
		part.Color = color
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		if shape then
			part.Shape = shape
		end
		part.Parent = m
		return part
	end
	p(Vector3.new(0.12, 1.8, 1.8), up, Color3.fromRGB(245, 245, 240), Enum.PartType.Cylinder)
	if recipeId == "Taco" then
		for _, x in ipairs({ -0.35, 0.35 }) do
			p(Vector3.new(0.18, 0.9, 0.9), CFrame.new(x, 0.45, 0), Color3.fromRGB(236, 206, 130), Enum.PartType.Cylinder)
			p(Vector3.new(0.3, 0.3, 0.3), CFrame.new(x, 0.86, -0.15), Color3.fromRGB(58, 140, 58), Enum.PartType.Ball)
			p(Vector3.new(0.3, 0.3, 0.3), CFrame.new(x, 0.86, 0.15), Color3.fromRGB(112, 62, 36), Enum.PartType.Ball)
		end
	elseif recipeId == "Quesadilla" then
		p(Vector3.new(0.25, 1.4, 1.4), CFrame.new(0, 0.15, 0) * up, Color3.fromRGB(226, 180, 90), Enum.PartType.Cylinder)
		p(Vector3.new(0.06, 0.06, 1.4), CFrame.new(0, 0.29, 0), Color3.fromRGB(150, 100, 40))
	else
		p(Vector3.new(1.1, 0.7, 0.7), CFrame.new(0, 0.6, 0) * up, Color3.fromRGB(245, 236, 214), Enum.PartType.Cylinder)
		p(Vector3.new(0.05, 0.6, 0.6), CFrame.new(0, 1.16, 0) * up, Color3.fromRGB(170, 110, 60), Enum.PartType.Cylinder)
		p(Vector3.new(0.08, 1, 0.08), CFrame.new(0.15, 1.4, 0) * CFrame.Angles(0, 0, math.rad(12)), Color3.fromRGB(236, 72, 153))
	end
	m.WorldPivot = CFrame.new()
	return m
end

local function attachVisual(player, recipeId)
	local char = player.Character
	if not char then
		return
	end
	local old = char:FindFirstChild("HeldDish")
	if old then
		old:Destroy()
	end
	if not recipeId then
		return
	end
	local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
	if not torso then
		return
	end
	local m = dishModel(recipeId)
	m:PivotTo(torso.CFrame * CFrame.new(0, -0.5, -1.5))
	for _, part in ipairs(m:GetChildren()) do
		local w = Instance.new("WeldConstraint")
		w.Part0 = torso
		w.Part1 = part
		w.Parent = part
	end
	m.Parent = char
end

local function handText(dish)
	local r = Config.Recipes[dish.Recipe]
	local names = {}
	for _, k in ipairs(Config.ToppingOrder[r.Pool or ""] or {}) do
		if dish.Picks[k] then
			table.insert(names, Config.Toppings[k].Name)
		end
	end
	local s = ("%s %s · %d%%"):format(r.Icon, r.Name, math.floor(dish.Timing + 0.5))
	if #names > 0 then
		s ..= "\n" .. table.concat(names, ", ")
	end
	return s
end

function CS.Init(registry)
	S = registry
	for _, plot in pairs(S.RestaurantService.Plots) do
		for _, d in ipairs(plot.Model:GetDescendants()) do
			if d:IsA("BasePart") and d.Name == "Station" then
				local t = d:GetAttribute("StationType")
				local pr = Instance.new("ProximityPrompt")
				pr.ActionText = t == "Drinks" and "Make a drink" or "Cook"
				pr.ObjectText = t == "Drinks" and "Aguas frescas" or "Grill"
				pr.MaxActivationDistance = 9
				pr.RequiresLineOfSight = false
				pr.HoldDuration = 0
				pr.Enabled = isStationUnlocked(d)
				pr.Parent = d
				stations[d] = { Plot = plot, Type = t }
				pr.Triggered:Connect(function(p)
					CS.Open(p, d)
				end)
			end
		end
	end
	S.Net.Get("CookFinish").OnServerInvoke = function(p, token, recipeId, scores, picks)
		local ok, res = pcall(CS.Finish, p, token, recipeId, scores, picks)
		if ok then
			return res
		end
		warn("[CookingService] " .. tostring(res))
		return { ok = false, msg = "Something went wrong in the kitchen." }
	end
	S.Net.Get("CookCancel").OnServerEvent:Connect(function(p, token)
		-- Only cancel the session the client means; a late cancel must not kill a newer one.
		local s = sessions[p]
		if s and s.Token == token then
			CS.CancelSession(p, false)
		end
	end)
	S.Net.Get("Discard").OnServerEvent:Connect(function(p)
		if hands[p] then
			CS.TakeHand(p)
			S.Net.Notify(p, "Dish tossed. Abuela pretends she didn't see that. 🙈")
		end
	end)
end

function CS.Open(player, station)
	local info = stations[station]
	local plot = info.Plot
	local existing = sessions[player]
	if existing then
		if existing.Station == station then
			return
		end
		CS.CancelSession(player, true) -- walked to another station: drop the old session
	end
	if not plot.Owner then
		S.Net.Notify(player, "Nobody runs this kitchen right now.", "warn")
		return
	end
	if not S.RestaurantService.CanWork(player, plot) then
		S.Net.Notify(player, "Ask to help at this kitchen's gate first. Then you can cook here!", "warn")
		return
	end
	local ownerData = S.DataService.Get(plot.Owner)
	if not ownerData then
		return
	end
	if ownerData.tutorial == 0 then
		S.Net.Notify(player, "Talk to Abuela first! 👵 She's inside the house.", "warn")
		return
	end
	local challenge = plot.Owner == player and S.AbuelaService.GetChallenge(player)
	if hands[player] and not challenge then
		S.Net.Notify(player, "Your hands are full! Serve that dish or toss it first.", "warn")
		return
	end
	local holder = busy[station]
	if holder and holder ~= player and holder.Parent then
		S.Net.Notify(player, "Someone is already cooking here.", "warn")
		return
	end
	local recipes = {}
	for _, id in ipairs(Config.RecipeOrder) do
		local r = Config.Recipes[id]
		if r.Station == info.Type then
			local allowed, practice = CS.RecipeAccess(ownerData, id)
			local steps = computeSteps(id, ownerData, practice and not challenge)
			table.insert(recipes, {
				Id = id, Name = r.Name, Icon = r.Icon, Locked = not allowed, Practice = practice and not challenge, Steps = steps,
			})
		end
	end
	local token = HttpService:GenerateGUID(false)
	sessions[player] = { Token = token, Station = station, Plot = plot, Type = info.Type, Start = os.clock() }
	busy[station] = player
	local cam = station:FindFirstChild("CamPoint")
	S.Net.Fire("OpenStation", player, {
		Token = token,
		Type = info.Type,
		Cam = cam and cam.CFrame,
		Recipes = recipes,
		Orders = S.CustomerService.GetOpenOrders(plot),
		Challenge = challenge and { Recipe = challenge.Lesson.Recipe, Rule = challenge.Lesson.RuleText } or nil,
	})
	task.delay(120, function()
		local s = sessions[player]
		if s and s.Token == token then
			CS.CancelSession(player, true)
		end
	end)
end

function CS.CancelSession(player, tellClient)
	local s = sessions[player]
	if not s then
		return
	end
	sessions[player] = nil
	if busy[s.Station] == player then
		busy[s.Station] = nil
	end
	if tellClient then
		S.Net.Fire("CloseStation", player)
	end
end

function CS.Finish(player, token, recipeId, scores, picks)
	local s = sessions[player]
	if not s or s.Token ~= token then
		return { ok = false, msg = "That cooking session expired." }
	end
	sessions[player] = nil
	if busy[s.Station] == player then
		busy[s.Station] = nil
	end
	local r = type(recipeId) == "string" and Config.Recipes[recipeId]
	if not r or r.Station ~= s.Type then
		return { ok = false, msg = "You can't make that here." }
	end
	local plot = s.Plot
	if not S.RestaurantService.CanWork(player, plot) then
		return { ok = false, msg = "You're no longer working in this kitchen." }
	end
	local ownerData = S.DataService.Get(plot.Owner)
	local allowed, practice = CS.RecipeAccess(ownerData, recipeId)
	if not allowed then
		return { ok = false, msg = "Abuela hasn't taught that recipe yet." }
	end
	if os.clock() - s.Start < r.MinSeconds then
		return { ok = false, msg = "Whoa, too fast! Even Abuela isn't that quick." }
	end
	local challenge = plot.Owner == player and S.AbuelaService.GetChallenge(player)
	local steps, auto = computeSteps(recipeId, ownerData, practice and not challenge)
	local timingScores = {}
	if type(scores) ~= "table" then
		scores = {}
	end
	local n = 0
	for _, st in ipairs(steps) do
		if st.Kind ~= "Pick" then
			n += 1
		end
	end
	for i = 1, n do
		local v = scores[i]
		if type(v) ~= "number" or v ~= v then
			v = 0
		end
		table.insert(timingScores, math.clamp(v, 0, 100))
	end
	for _ = 1, auto do
		table.insert(timingScores, 100)
	end
	local timing = 100
	if #timingScores > 0 then
		local sum = 0
		for _, v in ipairs(timingScores) do
			sum += v
		end
		timing = sum / #timingScores
	end
	local pickSet = {}
	if r.Pool and type(picks) == "table" then
		local allowedPicks = {}
		for _, k in ipairs(Config.ToppingOrder[r.Pool]) do
			allowedPicks[k] = true
		end
		for _, k in ipairs(picks) do
			if type(k) == "string" and allowedPicks[k] then
				pickSet[k] = true
			end
		end
	end
	local dish = { Recipe = recipeId, Timing = timing, Picks = pickSet }
	local myData = S.DataService.Get(player)
	if myData then
		myData.stats.cooked += 1
		myData.stats[recipeId] = (myData.stats[recipeId] or 0) + 1
	end
	if challenge and challenge.Lesson.Recipe == recipeId then
		S.AbuelaService.OnChallengeDish(player, dish)
		return { ok = true, Quality = timing, Challenge = true }
	end
	if hands[player] then
		return { ok = false, msg = "Your hands are full!" }
	end
	CS.SetHand(player, dish)
	if plot.Owner == player then
		S.AbuelaService.OnCooked(player, dish)
	end
	return { ok = true, Quality = timing }
end

function CS.SetHand(player, dish)
	hands[player] = dish
	attachVisual(player, dish.Recipe)
	player:SetAttribute("HandText", handText(dish))
end

function CS.GetHand(player)
	return hands[player]
end

function CS.TakeHand(player)
	local dish = hands[player]
	hands[player] = nil
	attachVisual(player, nil)
	player:SetAttribute("HandText", nil)
	return dish
end

function CS.OnDeath(player)
	CS.TakeHand(player)
	CS.CancelSession(player, true)
end

function CS.OnPlayerRemoving(player)
	CS.CancelSession(player, false)
	hands[player] = nil
end

return CS
