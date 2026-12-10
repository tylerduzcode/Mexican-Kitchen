-- CookingService: stations, dishes and the cooking framework.
--
-- The server owns every dish. A dish is created when a recipe is started (ingredients
-- are consumed then), moves stage by stage (Recipe.Stages), and is always somewhere:
-- being worked at a station, in a station slot, or in a player's hand. The client only
-- plays minigames and sends inputs; the server checks each stage, scores it, decides
-- where the dish goes next, and computes quality (Cooking/Quality.luau).
--
-- Permissions: food belongs to the kitchen (dish.Kitchen). Only the kitchen's owner and
-- crew can touch it, and of those only the owner or the cook who started a dish can
-- continue, pick up or toss it. Dishes can't be served at another kitchen.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local Shared = ReplicatedStorage:WaitForChild("AbuelaShared")
local Config = require(Shared:WaitForChild("Config"))
local Cooking = Shared:WaitForChild("Cooking")
local Kitchen = require(Cooking:WaitForChild("Stations"))
local Quality = require(Cooking:WaitForChild("Quality"))
local Mastery = require(Cooking:WaitForChild("Mastery"))
local Validate = require(Cooking:WaitForChild("Validate"))
local Pantry = require(Cooking:WaitForChild("Pantry"))
local DishModels = require(script.Parent:WaitForChild("DishModels"))
local PantryService = require(script.Parent:WaitForChild("PantryService"))

local CS = {}
local S
local sessions = {} -- player -> { Token, Station, Plot, Type, Start, LastActive, Dish? }
local hands = {} -- player -> dish
local busy = {} -- station part -> player using it
local stations = {} -- station part -> { Plot, Type, Slots = { [i] = dish | false }, Visuals = {} }
local dishes = {} -- dish id -> dish
local nextDishId = 0
local SESSION_IDLE = 120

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
	local lesson = Config.LessonById[ownerData.lesson]
	if lesson and lesson.Recipe == recipeId then
		return true, ownerData.lessonPhase == "practice"
	end
	return false, false
end

----------------------------------------------------------------------
-- Dish helpers
----------------------------------------------------------------------
local function recipeOf(dish)
	return Config.Recipes[dish.Recipe]
end

local function stageOf(dish)
	return recipeOf(dish).Stages[dish.Stage]
end

local function minigameOf(stage)
	return stage.Minigame or (Kitchen.Methods[stage.Method] and Kitchen.Methods[stage.Method].Minigame)
end

local function isInteractive(stage)
	return stage.Kind == "Skill" or stage.Kind == "Order"
end

local function ownerDataOf(dish)
	return dish.Kitchen.Owner and S.DataService.Get(dish.Kitchen.Owner)
end

-- Owner or the dish's own cook, and still allowed to work in that kitchen.
local function canHandle(player, dish)
	local plot = dish.Kitchen
	return S.RestaurantService.CanWork(player, plot) and (player == plot.Owner or player == dish.Cook)
end
CS.CanHandle = canHandle

local function handText(dish)
	local r = recipeOf(dish)
	if dish.Ruined then
		return ("💀 %s %s · ¡arruinado! Tíralo."):format(r.Icon, r.Name)
	end
	if not dish.Done then
		local st = stageOf(dish)
		return ("%s %s · sin terminar\n➡️ %s: %s"):format(r.Icon, r.Name, Kitchen.Stations[st.Station].Name, st.Label)
	end
	local names = {}
	for _, k in ipairs(Config.ToppingOrder[r.Pool or ""] or {}) do
		if dish.Picks[k] then
			table.insert(names, Config.Toppings[k].Name)
		end
	end
	local s = ("%s %s · %d%%"):format(r.Icon, r.Name, math.floor(dish.Quality + 0.5))
	if #names > 0 then
		s ..= "\n" .. table.concat(names, ", ")
	end
	return s
end

local function slotCFrame(station, i, n)
	local top = station.CFrame * CFrame.new(0, station.Size.Y / 2, 0)
	local step = math.min(1.8, station.Size.X / n)
	return top * CFrame.new((i - (n + 1) / 2) * step, 0, 0)
end

local function showSlotVisual(station, i, dish)
	local info = stations[station]
	if info.Visuals[i] then
		info.Visuals[i]:Destroy()
		info.Visuals[i] = nil
	end
	if not dish then
		return
	end
	local m = DishModels.Build(recipeOf(dish).Model)
	m.Name = "SlotDish"
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") then
			p.Anchored = true
		end
	end
	local base = slotCFrame(station, i, #info.Slots)
	m:PivotTo(base)
	local cf, size = m:GetBoundingBox()
	m:PivotTo(base * CFrame.new(0, base.Y - (cf.Y - size.Y / 2) + 0.02, 0))
	m.Parent = station.Parent
	info.Visuals[i] = m
end

-- Move a dish to a new place (nil = nowhere). Keeps hands, slots, visuals and the
-- dish's active cooking time in sync. loc: { Kind = "Hand"|"Slot"|"Work", ... }
local function setLocation(dish, loc, workStart)
	local old = dish.Location
	if old then
		if old.Kind == "Hand" then
			if hands[old.Player] == dish then
				hands[old.Player] = nil
				DishModels.AttachToCharacter(old.Player, nil)
				old.Player:SetAttribute("HandText", nil)
			end
		elseif old.Kind == "Slot" then
			local info = stations[old.Station]
			if info.Slots[old.Slot] == dish then
				info.Slots[old.Slot] = false
				showSlotVisual(old.Station, old.Slot, nil)
			end
		elseif old.Kind == "Work" then
			dish.WorkTime += os.clock() - dish.WorkStart
		end
	end
	dish.Location = loc
	if not loc then
		return
	end
	if loc.Kind == "Hand" then
		hands[loc.Player] = dish
		DishModels.AttachToCharacter(loc.Player, recipeOf(dish).Model)
		loc.Player:SetAttribute("HandText", handText(dish))
	elseif loc.Kind == "Slot" then
		stations[loc.Station].Slots[loc.Slot] = dish
		showSlotVisual(loc.Station, loc.Slot, dish)
	elseif loc.Kind == "Work" then
		dish.WorkStart = workStart or os.clock()
	end
end

local function destroyDish(dish)
	setLocation(dish, nil)
	dishes[dish.Id] = nil
end

-- Slots in use at a station: its base count plus upgrades (Stations.ExtraSlots).
-- Every station is built with room for the upgrades; capacity decides how many count.
local function capacity(station)
	local info = stations[station]
	local def = Kitchen.Stations[info.Type]
	local n = def and def.Slots or 1
	local data = info.Plot.Owner and S.DataService.Get(info.Plot.Owner)
	if data then
		for up, fx in pairs(Kitchen.ExtraSlots) do
			if fx.Station == info.Type and data.upgrades[up] then
				n += fx.Slots
			end
		end
	end
	return math.min(n, #info.Slots)
end

local function freeSlot(station)
	local slots = stations[station].Slots
	for i = 1, capacity(station) do
		if not slots[i] then
			return i
		end
	end
	return nil
end

-- Somewhere safe for a dish that has to leave a station or a player: a free slot at
-- that station, else the player's free hands, else it's lost.
local function park(dish, station, player)
	local i = station and freeSlot(station)
	if i then
		setLocation(dish, { Kind = "Slot", Station = station, Slot = i })
		return "slot"
	end
	if player and player.Parent and not hands[player] then
		setLocation(dish, { Kind = "Hand", Player = player })
		return "hand"
	end
	destroyDish(dish)
	return "lost"
end

local function newDish(recipeId, plot, cook, mode, practice)
	nextDishId += 1
	local dish = {
		Id = "d" .. nextDishId,
		Recipe = recipeId,
		Kitchen = plot,
		Cook = cook,
		CookName = cook.DisplayName,
		Stage = 1,
		Results = {}, -- [stageIndex] = { Score?, Mistake?, Auto? }
		Picks = {}, -- set of picked toppings (Order stages)
		Mode = mode.Id,
		RewardMult = mode.Reward or 1,
		Practice = practice,
		WorkTime = 0,
		Done = false,
		Ruined = false,
		Quality = 0,
	}
	dishes[dish.Id] = dish
	return dish
end

-- Stages that need no player: Quick stages, upgrade-automated ones (TortillaPress),
-- and skill stages in quick mode.
local function autoScore(dish, stage, ownerData)
	if stage.Kind == "Quick" then
		return 100
	end
	if stage.Kind == "Skill" then
		if stage.AutoWith and ownerData and ownerData.upgrades[stage.AutoWith] then
			return 100
		end
		local mode = Mastery.ById[dish.Mode]
		if mode and mode.Quick then
			return mode.QuickScore
		end
	end
	return nil
end

local function advanceAuto(dish)
	local ownerData = ownerDataOf(dish)
	local stages = recipeOf(dish).Stages
	while dish.Stage <= #stages do
		local score = autoScore(dish, stages[dish.Stage], ownerData)
		if not score then
			break
		end
		dish.Results[dish.Stage] = { Score = score, Auto = true }
		dish.Stage += 1
	end
end

-- The stage as the client plays it, tuned by upgrades, cooking mode and practice.
local function stageView(dish)
	local st = stageOf(dish)
	local ownerData = ownerDataOf(dish)
	local mg = minigameOf(st)
	local v = {
		Dish = dish.Id, Index = dish.Stage, Total = #recipeOf(dish).Stages, Recipe = dish.Recipe, Practice = dish.Practice,
		Id = st.Id, Kind = st.Kind, Minigame = mg, Label = st.Label, Hint = st.Hint or "",
		Pool = st.Pool, Speed = st.Speed, Width = st.Width, Rate = st.Rate,
	}
	for up, fx in pairs(Kitchen.UpgradeEffects) do
		if fx.Minigame == mg and ownerData and ownerData.upgrades[up] then
			for _, f in ipairs({ "Width", "Speed", "Rate" }) do
				if fx[f] and v[f] then
					v[f] *= fx[f]
				end
			end
		end
	end
	local mode = Mastery.ById[dish.Mode] or Mastery.ById.Beginner
	if not mode.Quick then
		for _, f in ipairs({ "Width", "Speed", "Rate" }) do
			if mode[f] and v[f] then
				v[f] *= mode[f]
			end
		end
	end
	if dish.Practice and v.Width then
		v.Width *= Config.PracticeWidthBonus
	end
	return v
end

local function mistakeSummary(dish)
	local out = {}
	for _, res in pairs(dish.Results) do
		if res.Mistake then
			out[res.Mistake] = (out[res.Mistake] or 0) + 1
		end
	end
	return out
end

-- A dish for the picker, as this player sees it at this station type.
local function dishView(player, dish, stationType)
	local r = recipeOf(dish)
	local v = {
		Id = dish.Id, Recipe = dish.Recipe, Icon = r.Icon, Name = r.Name, Cook = dish.CookName,
		Progress = math.min(dish.Stage - 1, #r.Stages), Total = #r.Stages, Done = dish.Done, Ruined = dish.Ruined,
		InHand = dish.Location and dish.Location.Kind == "Hand",
	}
	local mine = canHandle(player, dish)
	local inSlot = dish.Location and dish.Location.Kind == "Slot"
	v.CanDiscard = inSlot and S.RestaurantService.CanWork(player, dish.Kitchen) and (player == dish.Kitchen.Owner or player == dish.Cook)
	if dish.Done then
		v.Status = dish.Ruined and "💀 Arruinado" or ("✅ Listo · %d%%"):format(math.floor(dish.Quality + 0.5))
		v.CanTake = mine and inSlot
	elseif dish.ReadyAt then
		local left = dish.ReadyAt - os.clock()
		v.ReadyIn = math.max(0, left)
		v.Status = left > 0 and ("⏳ " .. stageOf(dish).Label) or "✅ ¡Ya está! Recógelo"
		v.CanTake = mine and inSlot and left <= 0
	else
		local st = stageOf(dish)
		if st.Station ~= stationType then
			v.Status = "➡️ Llévalo a " .. Kitchen.Stations[st.Station].Name
			v.CanTake = mine and inSlot
		else
			v.Status = "Siguiente: " .. st.Label
			v.CanContinue = mine
		end
	end
	return v
end

----------------------------------------------------------------------
-- Sessions
----------------------------------------------------------------------
local function endSession(player)
	local s = sessions[player]
	if not s then
		return
	end
	sessions[player] = nil
	if busy[s.Station] == player then
		busy[s.Station] = nil
	end
end

-- A finished dish: score it, count it, then hand it over (or to Abuela's test).
local function complete(player, s, dish)
	local r = recipeOf(dish)
	local worked = dish.WorkTime + (os.clock() - dish.WorkStart)
	if worked < r.MinSeconds then
		destroyDish(dish)
		endSession(player)
		return { ok = false, msg = "Whoa, too fast! Even Abuela isn't that quick." }
	end
	dish.Done = true
	dish.Quality, dish.Ruined = Quality.CookQuality(r, dish.Results)
	local myData = S.DataService.Get(player)
	if myData then
		myData.stats.cooked += 1
		myData.stats[dish.Recipe] = (myData.stats[dish.Recipe] or 0) + 1
		if not dish.Ruined and not dish.Practice and dish.Quality >= Mastery.SuccessQuality then
			myData.mastery[dish.Recipe] = (myData.mastery[dish.Recipe] or 0) + 1
		end
		if not dish.Ruined and not dish.Practice and dish.Quality >= 90 then
			myData.stats.perfect += 1
		end
		S.ProgressionService.Refresh(player) -- metas may be ready to claim
	end
	endSession(player)
	local result = { ok = true, Next = "done", Quality = dish.Quality, Ruined = dish.Ruined, Mistakes = mistakeSummary(dish) }
	local plot = dish.Kitchen
	local challenge = plot.Owner == player and S.AbuelaService.GetChallenge(player)
	if challenge and challenge.Lesson.Recipe == dish.Recipe then
		destroyDish(dish)
		S.AbuelaService.OnChallengeDish(player, dish)
		result.Challenge = true
		return result
	end
	if hands[player] then
		local where = park(dish, s.Station, nil)
		if where == "lost" then
			return { ok = false, msg = "Your hands are full!" }
		end
		result.Parked = true
		return result
	end
	setLocation(dish, { Kind = "Hand", Player = player })
	if plot.Owner == player then
		S.AbuelaService.OnCooked(player, dish)
	end
	return result
end

-- After a dish moved forward: finish it, keep cooking here, start a background
-- stage in a slot, or hand it over to carry to the next station.
local function progress(player, s, dish)
	advanceAuto(dish)
	local r = recipeOf(dish)
	if dish.Stage > #r.Stages then
		return complete(player, s, dish)
	end
	local st = stageOf(dish)
	if st.Station == s.Type and isInteractive(st) then
		if not (dish.Location and dish.Location.Kind == "Work") then
			setLocation(dish, { Kind = "Work", Station = s.Station, Player = player })
		end
		s.Dish = dish
		s.LastActive = os.clock()
		return { ok = true, Next = "continue", Stage = stageView(dish) }
	end
	if st.Kind == "Background" and st.Station == s.Type then
		local i = freeSlot(s.Station)
		if i then
			dish.ReadyAt = os.clock() + st.Seconds
			setLocation(dish, { Kind = "Slot", Station = s.Station, Slot = i })
			endSession(player)
			return { ok = true, Next = "background", Label = st.Label, ReadyIn = st.Seconds }
		end
	end
	-- Next step is at another station (or there's no room here): carry it.
	endSession(player)
	local where = park(dish, hands[player] and s.Station or nil, player)
	if where == "lost" then
		return { ok = false, msg = "No room for that dish, so it was lost." }
	end
	local noRoom = st.Kind == "Background" and st.Station == s.Type
	local nextStep = noRoom and "noroom" or (where == "hand" and "move" or "parked")
	return { ok = true, Next = nextStep, Station = Kitchen.Stations[st.Station].Name, Label = st.Label }
end

function CS.CancelSession(player, tellClient)
	local s = sessions[player]
	if not s then
		return
	end
	local dish = s.Dish
	endSession(player)
	if dish and dish.Location and dish.Location.Kind == "Work" then
		-- Walking away mid-recipe parks the dish here so it can be finished later.
		local where = park(dish, s.Station, player)
		if where == "lost" then
			S.Net.Notify(player, "No room to set your dish down, so it was tossed.", "warn")
		end
	end
	if tellClient then
		S.Net.Fire("CloseStation", player)
	end
end

local function pickerData(player, s)
	local plot, info = s.Plot, stations[s.Station]
	local ownerData = S.DataService.Get(plot.Owner)
	local myData = S.DataService.Get(player)
	local challenge = plot.Owner == player and S.AbuelaService.GetChallenge(player)
	local hand = hands[player]
	local continueHere, atStation = {}, {}
	if hand and hand.Kitchen == plot and not hand.Done and not hand.ReadyAt and stageOf(hand).Station == s.Type and canHandle(player, hand) then
		table.insert(continueHere, dishView(player, hand, s.Type))
	end
	for _, d in ipairs(info.Slots) do
		if d then
			local v = dishView(player, d, s.Type)
			table.insert(v.CanContinue and continueHere or atStation, v)
		end
	end
	local canStart = hand == nil or (challenge and true or false)
	local recipes = {}
	for _, id in ipairs(Config.RecipeOrder) do
		local r = Config.Recipes[id]
		if r.Station == s.Type then
			local allowed, practice = CS.RecipeAccess(ownerData, id)
			practice = practice and not challenge
			local mode = Mastery.Resolve(myData, id, myData.cookMode, practice or challenge)
			table.insert(recipes, {
				Id = id, Name = r.Name, Icon = r.Icon, Locked = not allowed, Practice = practice, Blocked = not canStart,
				UnlockLevel = r.Unlock.Level > 1 and r.Unlock.Level or nil, Mentor = r.Teach.Mentor,
				Mastery = Mastery.Count(myData, id), Mode = mode.Id,
			})
		end
	end
	local cam = s.Station:FindFirstChild("CamPoint")
	return {
		Token = s.Token,
		Type = s.Type,
		StationName = Kitchen.Stations[s.Type].Name,
		Cam = cam and cam.CFrame,
		Recipes = recipes,
		Continue = continueHere,
		Here = atStation,
		CookMode = myData.cookMode,
		Orders = S.CustomerService.GetOpenOrders(plot),
		Challenge = challenge and { Recipe = challenge.Lesson.Recipe, Rule = challenge.Lesson.RuleText } or nil,
	}
end

function CS.Open(player, station)
	local info = stations[station]
	local plot = info.Plot
	local existing = sessions[player]
	if existing then
		if existing.Station == station then
			return
		end
		CS.CancelSession(player, true) -- walked to another station: park what you were making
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
	local myData = S.DataService.Get(player)
	if not ownerData or not myData then
		return
	end
	if not ownerData.met then
		S.Net.Notify(player, "Talk to Abuela first! 👵 She's inside the house.", "warn")
		return
	end
	local challenge = plot.Owner == player and S.AbuelaService.GetChallenge(player)
	local hand = hands[player]
	if hand and hand.Done and not challenge then
		S.Net.Notify(player, "Your hands are full! Serve that dish or toss it first.", "warn")
		return
	end
	local holder = busy[station]
	if holder and holder ~= player and holder.Parent then
		S.Net.Notify(player, "Someone is already cooking here.", "warn")
		return
	end
	local token = HttpService:GenerateGUID(false)
	local s = { Token = token, Station = station, Plot = plot, Type = info.Type, Start = os.clock(), LastActive = os.clock() }
	sessions[player] = s
	busy[station] = player
	S.Net.Fire("OpenStation", player, pickerData(player, s))
	task.spawn(function()
		while sessions[player] == s do
			task.wait(10)
			if sessions[player] == s and os.clock() - s.LastActive > SESSION_IDLE then
				CS.CancelSession(player, true)
			end
		end
	end)
end

-- Picker actions: start a recipe, continue / take / toss a dish.
function CS.Action(player, token, action, arg, wantedMode)
	local s = sessions[player]
	if not s or s.Token ~= token then
		return { ok = false, msg = "That cooking session expired." }
	end
	if s.Dish then
		return { ok = false, msg = "Finish what you're cooking first." }
	end
	local plot = s.Plot
	if not S.RestaurantService.CanWork(player, plot) then
		CS.CancelSession(player, false)
		return { ok = false, msg = "You're no longer working in this kitchen." }
	end
	s.LastActive = os.clock()
	if action == "start" then
		local r = type(arg) == "string" and Config.Recipes[arg]
		if not r or r.Station ~= s.Type then
			return { ok = false, msg = "You can't make that here." }
		end
		local ownerData = S.DataService.Get(plot.Owner)
		local myData = S.DataService.Get(player)
		local allowed, practice = CS.RecipeAccess(ownerData, arg)
		if not allowed then
			return { ok = false, msg = "Abuela hasn't taught that recipe yet." }
		end
		local challenge = plot.Owner == player and S.AbuelaService.GetChallenge(player)
		if hands[player] and not challenge then
			return { ok = false, msg = "Your hands are full!" }
		end
		local has, missing = PantryService.Has(plot, r.Uses)
		if not has then
			return { ok = false, msg = ("You're out of %s!"):format(Pantry[missing].Name) }
		end
		PantryService.Consume(plot, r.Uses)
		practice = practice and not challenge
		local mode = Mastery.Resolve(myData, arg, type(wantedMode) == "string" and wantedMode or myData.cookMode, practice or challenge)
		local dish = newDish(arg, plot, player, mode, practice)
		-- Cooking time counts from opening the station, as it always has.
		setLocation(dish, { Kind = "Work", Station = s.Station, Player = player }, s.Start)
		s.Dish = dish
		return progress(player, s, dish)
	end
	local dish = type(arg) == "string" and dishes[arg]
	if not dish or dish.Kitchen ~= plot then
		return { ok = false, msg = "That dish is gone." }
	end
	local loc = dish.Location
	local inMyHand = loc.Kind == "Hand" and loc.Player == player
	local inThisStation = loc.Kind == "Slot" and loc.Station == s.Station
	if action == "discard" then
		if not inThisStation or not (player == plot.Owner or player == dish.Cook) then
			return { ok = false, msg = "Only the kitchen's owner or the cook can toss that dish." }
		end
		destroyDish(dish)
		return { ok = true, Next = "refresh", Picker = pickerData(player, s) }
	end
	if not canHandle(player, dish) or not (inMyHand or inThisStation) then
		return { ok = false, msg = ("That's %s's dish. Only they or the kitchen's owner can touch it."):format(dish.CookName) }
	end
	if action == "continue" then
		if dish.Done or dish.ReadyAt or stageOf(dish).Station ~= s.Type then
			return { ok = false, msg = "That dish can't be continued here." }
		end
		setLocation(dish, { Kind = "Work", Station = s.Station, Player = player })
		s.Dish = dish
		return progress(player, s, dish)
	elseif action == "take" then
		if not inThisStation then
			return { ok = false, msg = "That dish isn't here." }
		end
		if dish.ReadyAt then
			local now = os.clock()
			if now < dish.ReadyAt then
				return { ok = false, msg = "Not ready yet. ¡Paciencia!" }
			end
			-- Collect a background stage: on time is perfect, late costs, very late burns.
			local st = stageOf(dish)
			local late = now - dish.ReadyAt
			local score = late <= st.Window and 100 or (late <= st.Window * 3 and 55 or 0)
			dish.Results[dish.Stage] = { Score = score, Mistake = Quality.Classify(st, score, { Severe = late > st.Window * 3 }) }
			dish.ReadyAt = nil
			dish.Stage += 1
			setLocation(dish, { Kind = "Work", Station = s.Station, Player = player })
			s.Dish = dish
			return progress(player, s, dish)
		end
		if hands[player] then
			return { ok = false, msg = "Your hands are full!" }
		end
		setLocation(dish, { Kind = "Hand", Player = player })
		endSession(player)
		return { ok = true, Next = "taken" }
	end
	return { ok = false, msg = "Unknown action." }
end

-- One stage's input from the client's minigame.
function CS.Stage(player, token, dishId, index, input)
	local s = sessions[player]
	if not s or s.Token ~= token then
		return { ok = false, msg = "That cooking session expired." }
	end
	local dish = s.Dish
	if not dish or dish.Id ~= dishId or not dish.Location or dish.Location.Kind ~= "Work" then
		return { ok = false, msg = "That cooking session expired." }
	end
	if not S.RestaurantService.CanWork(player, s.Plot) then
		return { ok = false, msg = "You're no longer working in this kitchen." }
	end
	if index ~= dish.Stage then
		return { ok = false, msg = "Out of step, mijo. Try again." }
	end
	s.LastActive = os.clock()
	input = type(input) == "table" and input or {}
	local st = stageOf(dish)
	local score, mistake
	if st.Kind == "Skill" then
		score = input.Score
		if type(score) ~= "number" or score ~= score then
			score = 0
		end
		score = math.clamp(score, 0, 100)
		local overflow = input.Overflow == true and minigameOf(st) == "Pour"
		mistake = Quality.Classify(st, score, { Overflow = overflow })
		dish.Results[index] = { Score = score, Mistake = mistake }
	elseif st.Kind == "Order" then
		local allowedPicks = {}
		for _, k in ipairs(Config.ToppingOrder[st.Pool] or {}) do
			allowedPicks[k] = true
		end
		for _, k in ipairs(type(input.Picks) == "table" and input.Picks or {}) do
			if type(k) == "string" and allowedPicks[k] then
				dish.Picks[k] = true
			end
		end
		dish.Results[index] = {}
	else
		return { ok = false, msg = "That step doesn't need you." }
	end
	dish.Stage += 1
	local res = progress(player, s, dish)
	res.Score, res.Mistake = score, mistake
	return res
end

----------------------------------------------------------------------
-- Hands
----------------------------------------------------------------------
function CS.GetHand(player)
	return hands[player]
end

-- Removes the dish in hand from the game and returns it (served, tasted, tossed).
function CS.TakeHand(player)
	local dish = hands[player]
	if dish then
		destroyDish(dish)
	end
	return dish
end

-- Crew member leaving a kitchen: what they hold stays in that kitchen.
function CS.ReturnToKitchen(player)
	CS.CancelSession(player, true)
	local dish = hands[player]
	if not dish or S.RestaurantService.GetOwnedPlot(player) == dish.Kitchen then
		return
	end
	for station, info in pairs(stations) do
		if info.Plot == dish.Kitchen and freeSlot(station) then
			park(dish, station, nil)
			S.Net.Notify(player, "You left your dish in that kitchen.")
			return
		end
	end
	destroyDish(dish)
end

-- Kitchen closing (owner left): every dish that belongs to it goes away.
function CS.ClearKitchen(plot)
	for _, dish in pairs(dishes) do
		if dish.Kitchen == plot then
			destroyDish(dish)
		end
	end
end

function CS.OnDeath(player)
	CS.TakeHand(player)
	CS.CancelSession(player, true)
end

function CS.OnPlayerRemoving(player)
	CS.CancelSession(player, false)
	local plot = S.RestaurantService.GetOwnedPlot(player)
	if plot then
		CS.ClearKitchen(plot)
	end
	CS.ReturnToKitchen(player)
	local dish = hands[player]
	if dish then
		destroyDish(dish)
	end
	hands[player] = nil
end

----------------------------------------------------------------------
-- Setup + recipe validation
----------------------------------------------------------------------
local function validateRecipes()
	local errors = Validate.Run({
		Config = Config,
		Recipes = Config.Recipes,
		Order = Config.RecipeOrder,
		Kitchen = Kitchen,
		Pantry = Pantry,
		Models = DishModels.Keys,
	})
	for _, e in ipairs(Validate.Progression(Config, Kitchen)) do
		table.insert(errors, e)
	end
	-- every station a recipe uses must exist in the kitchens
	local built = {}
	for _, info in pairs(stations) do
		built[info.Type] = true
	end
	for id, r in pairs(Config.Recipes) do
		for _, st in ipairs(r.Stages or {}) do
			if Kitchen.Stations[st.Station] and not built[st.Station] then
				table.insert(errors, ("Recipe %s: no kitchen has a %s station"):format(id, st.Station))
			end
		end
	end
	if #errors > 0 then
		for _, e in ipairs(errors) do
			warn("[RecipeCheck] " .. e)
		end
		if RunService:IsStudio() then
			error(("[RecipeCheck] %d recipe data problem(s); see the warnings above."):format(#errors))
		end
	end
	return errors
end
CS.ValidateRecipes = validateRecipes

function CS.Init(registry)
	S = registry
	task.spawn(DishModels.Prewarm)
	for _, plot in pairs(S.RestaurantService.Plots) do
		for _, d in ipairs(plot.Model:GetDescendants()) do
			if d:IsA("BasePart") and d.Name == "Station" then
				local t = d:GetAttribute("StationType")
				local def = Kitchen.Stations[t]
				local pr = Instance.new("ProximityPrompt")
				pr.ActionText = def and def.Action or "Cook"
				pr.ObjectText = t == "Drinks" and "Aguas frescas" or "Grill"
				pr.MaxActivationDistance = 9
				pr.RequiresLineOfSight = false
				pr.HoldDuration = 0
				pr.Enabled = isStationUnlocked(d)
				pr.Parent = d
				local slots = {}
				local room = def and def.Slots or 1
				for _, fx in pairs(Kitchen.ExtraSlots) do
					if fx.Station == t then
						room += fx.Slots
					end
				end
				for i = 1, room do
					slots[i] = false
				end
				stations[d] = { Plot = plot, Type = t, Slots = slots, Visuals = {} }
				pr.Triggered:Connect(function(p)
					CS.Open(p, d)
				end)
			end
		end
	end
	validateRecipes()
	local function guard(name, fn)
		return function(p, ...)
			local ok, res = pcall(fn, p, ...)
			if ok then
				if not res.ok and sessions[p] then
					CS.CancelSession(p, false)
				end
				return res
			end
			warn("[CookingService] " .. name .. ": " .. tostring(res))
			CS.CancelSession(p, false)
			return { ok = false, msg = "Something went wrong in the kitchen." }
		end
	end
	S.Net.Get("CookAction").OnServerInvoke = guard("Action", CS.Action)
	S.Net.Get("CookStage").OnServerInvoke = guard("Stage", CS.Stage)
	S.Net.Get("CookCancel").OnServerEvent:Connect(function(p, token)
		-- Only cancel the session the client means; a late cancel must not kill a newer one.
		local s = sessions[p]
		if s and s.Token == token then
			CS.CancelSession(p, false)
		end
	end)
	S.Net.Get("Discard").OnServerEvent:Connect(function(p)
		local dish = hands[p]
		if not dish then
			return
		end
		local plot = dish.Kitchen
		if p ~= plot.Owner and p ~= dish.Cook then
			S.Net.Notify(p, "Only the kitchen's owner can toss that dish.", "warn")
			return
		end
		CS.TakeHand(p)
		S.Net.Notify(p, "Dish tossed. Abuela pretends she didn't see that. 🙈")
	end)
	S.Net.Get("SetCookMode").OnServerEvent:Connect(function(p, modeId)
		local d = S.DataService.Get(p)
		if d and type(modeId) == "string" and Mastery.ById[modeId] then
			d.cookMode = modeId
		end
	end)
end

return CS
