-- AbuelaService: Chapter 1 story. Abuela greets you, then teaches each recipe in
-- three parts: she demonstrates, you practice once (she tastes it), then you prove
-- it in a timed test. After the last lesson she opens your street stand.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("AbuelaShared"):WaitForChild("Config"))

local A = {}
local S
local challenges = {} -- player -> { Lesson, Index, EndAt, Made }
local rng = Random.new()
local LESSONS = #Config.Lessons

local function pick(t)
	return t[rng:NextInteger(1, #t)]
end

local function getData(p)
	return S.DataService.Get(p)
end

-- The lesson in progress, found by its stable Id, and its position in Chapter 1.
local function currentLesson(d)
	local l = Config.LessonById[d.lesson]
	return l, l and l.Index
end

local function workSpotFor(recipeId)
	return Config.Recipes[recipeId].Station == "Drinks" and "DrinksWork" or "GrillWork"
end

function A.Init(registry)
	S = registry
	S.Net.Get("AbuelaAction").OnServerEvent:Connect(function(player, action)
		if action == "StartChallenge" then
			A.StartChallenge(player)
		end
	end)
end

function A.Dialogue(player, lines, actions)
	S.Net.Fire("Dialogue", player, { Speaker = "Abuela", Lines = lines, Actions = actions })
end

function A.Say(player, text)
	S.Net.Fire("Dialogue", player, { Speaker = "Abuela", Lines = { text }, AutoClose = true })
end

function A.GetChallenge(player)
	return challenges[player]
end

-- Abuela's propina for lesson work (Config.LessonPay), so early dishes always pay.
local function pay(player, p, text)
	if p.XP > 0 then
		S.ProgressionService.AddXP(player, p.XP)
	end
	S.ProgressionService.AddCoins(player, p.Coins)
	S.Net.Fire("Effect", player, "Bonus", { Coins = p.Coins, XP = p.XP, Text = text })
end

----------------------------------------------------------------------
-- Abuela NPC
----------------------------------------------------------------------
function A.SpawnAbuela(plot)
	A.RemoveAbuela(plot)
	local m = S.NPC.Create({
		Name = "Abuela",
		Skin = Color3.fromRGB(190, 135, 98),
		Shirt = Color3.fromRGB(96, 52, 110),
		Pants = Color3.fromRGB(70, 40, 60),
		Hair = Color3.fromRGB(215, 215, 220),
		Bun = true,
		Shawl = Color3.fromRGB(200, 70, 70),
	})
	m.Parent = plot.Model
	S.NPC.PlaceAt(m, plot.Model.AbuelaSpot.CFrame)
	local head = m:FindFirstChild("Head") or m.PrimaryPart
	local bb = Instance.new("BillboardGui")
	bb.Name = "AbuelaTag"
	bb.Size = UDim2.fromOffset(160, 62)
	bb.StudsOffset = Vector3.new(0, 2.6, 0)
	bb.MaxDistance = 90
	bb.LightInfluence = 0
	bb.Adornee = head
	local alert = Instance.new("TextLabel")
	alert.Name = "Alert"
	alert.BackgroundTransparency = 1
	alert.Size = UDim2.new(1, 0, 0, 34)
	alert.Font = Enum.Font.FredokaOne
	alert.TextScaled = true
	alert.Text = "❗"
	alert.Visible = false
	alert.Parent = bb
	local name = Instance.new("TextLabel")
	name.BackgroundTransparency = 1
	name.Position = UDim2.fromOffset(0, 36)
	name.Size = UDim2.new(1, 0, 0, 24)
	name.Font = Enum.Font.FredokaOne
	name.TextScaled = true
	name.Text = "Abuela 👵"
	name.TextColor3 = Color3.new(1, 1, 1)
	name.TextStrokeTransparency = 0.3
	name.Parent = bb
	bb.Parent = head
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Talk"
	prompt.ObjectText = "Abuela"
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.HoldDuration = 0
	prompt.Parent = m.PrimaryPart
	prompt.Triggered:Connect(function(p)
		A.Talk(p, plot)
	end)
	plot.Abuela = m
	S.NPC.Play(m, "Idle")
	A.UpdateMarker(plot)
end

function A.RemoveAbuela(plot)
	if plot.Abuela then
		plot.Abuela:Destroy()
		plot.Abuela = nil
	end
	plot.AbuelaBusy = false
end

function A.UpdateMarker(plot)
	local m = plot.Abuela
	if not m then
		return
	end
	local head = m:FindFirstChild("Head") or m.PrimaryPart
	local tag = head and head:FindFirstChild("AbuelaTag")
	if not tag then
		return
	end
	local d = plot.Owner and getData(plot.Owner)
	local show = false
	if d then
		show = not d.met or (currentLesson(d) ~= nil and d.lessonPhase == "prove" and not challenges[plot.Owner])
	end
	tag.Alert.Visible = show
end

-- Abuela walks to the station, "cooks" for a moment, and walks back.
function A.Demonstrate(plot, recipeId)
	local m = plot.Abuela
	if not m or plot.AbuelaBusy then
		return
	end
	plot.AbuelaBusy = true
	-- While she cooks, her Talk prompt would steal the E press from the station.
	local talk = m.PrimaryPart and m.PrimaryPart:FindFirstChildOfClass("ProximityPrompt")
	if talk then
		talk.Enabled = false
	end
	task.spawn(function()
		local work = plot.Model:FindFirstChild(workSpotFor(recipeId))
		local home = plot.Model.AbuelaSpot
		local door = home.CFrame * CFrame.new(0, 0, 9) -- out through the doorway onto the patio (she faces into the house)
		if work and m.Parent then
			S.NPC.WalkTo(m, door, 7)
			S.NPC.WalkTo(m, work.CFrame, 7)
			local station
			for _, d in ipairs(plot.Model.Kitchen:GetChildren()) do
				if d.Name == "Station" and d:GetAttribute("StationType") == Config.Recipes[recipeId].Station then
					station = d
				end
			end
			local smoke
			if station then
				smoke = Instance.new("Smoke")
				smoke.Size = 1.2
				smoke.RiseVelocity = 3
				smoke.Opacity = 0.12
				smoke.Color = Color3.fromRGB(240, 240, 240)
				smoke.Parent = station
			end
			task.wait(7)
			if smoke then
				smoke:Destroy()
			end
			if m.Parent then
				S.NPC.WalkTo(m, door, 7)
			end
			if m.Parent then
				S.NPC.WalkTo(m, home.CFrame, 7)
			end
		end
		if talk then
			talk.Enabled = true
		end
		plot.AbuelaBusy = false
	end)
end

----------------------------------------------------------------------
-- Objectives
----------------------------------------------------------------------
-- Is a recipe available yet (Unlock), separate from whether anyone taught it (Teach)?
function A.IsUnlocked(d, r)
	local u = r.Unlock
	return d.level >= u.Level and (not u.Graduated or d.graduated)
end

-- Abuela teaches her talk-taught recipes (like pozole) once they unlock.
-- Lesson-taught recipes are learned by passing the lesson instead.
local function teachUnlockedRecipes(player, d)
	for _, id in ipairs(Config.RecipeOrder) do
		local r = Config.Recipes[id]
		if r.Teach.Mentor == "Abuela" and r.Teach.Talk and not d.recipes[id] and A.IsUnlocked(d, r) then
			d.recipes[id] = true
			local where = r.Station == "Drinks" and "the drinks counter" or "the grill"
			S.Net.Notify(player, ("Recipe learned: %s %s! Find it at %s."):format(r.Icon, r.Name, where), "unlock")
			A.Dialogue(player, Config[r.Teach.Talk])
		end
	end
end

function A.UpdateObjective(player)
	local d = getData(player)
	if not d then
		return
	end
	teachUnlockedRecipes(player, d)
	local text
	local lesson, idx = currentLesson(d)
	if not d.met then
		text = "Talk to Abuela 👵 — she's waiting for you in the house"
	elseif lesson then
		local where = Config.Recipes[lesson.Recipe].Station == "Drinks" and "the drinks counter 🥛" or "the grill 🔥"
		local prefix = ("Lesson %d/%d · %s — "):format(idx, LESSONS, lesson.Title)
		if challenges[player] then
			text = prefix .. "TEST! " .. lesson.RuleText
		elseif d.lessonPhase == "practice" then
			text = prefix .. "practice one at " .. where
		else
			text = prefix .. "talk to Abuela to take the test ⏱️"
		end
	else
		text = S.EconomyService.NextGoalText(d)
	end
	player:SetAttribute("Objective", text)
	local plot = S.RestaurantService.GetOwnedPlot(player)
	if plot then
		A.UpdateMarker(plot)
	end
end

----------------------------------------------------------------------
-- Talking to Abuela
----------------------------------------------------------------------
local function checkDish(lesson, dish)
	if dish.Ruined or dish.Quality < lesson.MinQuality then
		return false, "Too burnt or too raw — that one doesn't count!"
	end
	for _, k in ipairs(lesson.Required or {}) do
		if not dish.Picks[k] then
			return false, ("You forgot the %s!"):format(Config.Toppings[k].Name)
		end
	end
	if lesson.RequireOneOf then
		local any = false
		for _, k in ipairs(lesson.RequireOneOf) do
			if dish.Picks[k] then
				any = true
			end
		end
		if not any then
			return false, "¿Y la salsa? Where's the salsa, mijo?"
		end
	end
	for _, k in ipairs(lesson.Forbidden or {}) do
		if dish.Picks[k] then
			return false, ("%s? That's a different kind of taco, mijo!"):format(Config.Toppings[k].Name)
		end
	end
	return true, nil
end

local function testActions()
	return {
		{ Id = "StartChallenge", Label = "¡Listo! Start the test ⏱️" },
		{ Id = "Close", Label = "Let me practice more", Primary = false },
	}
end

function A.Talk(player, plot)
	if plot.Owner ~= player then
		A.Dialogue(player, { pick({
			"¡Hola, mijo! Are you helping in this kitchen today? ¡Qué bueno!",
			"Wash your hands before you touch my comal, eh?",
			"The customers are hungry! ¡Ándale, ándale!",
		}) })
		return
	end
	local d = getData(player)
	if not d then
		return
	end
	local lesson = currentLesson(d)
	if not d.met then
		local first = Config.Lessons[1]
		local lines = {
			"¡Mijo! ¡Por fin llegaste! Welcome to my kitchen. 👵",
			"Before you can open your own place, you need to learn my recipes. Every great cook starts with an apron — here, this one was mine.",
			("Lesson one: %s."):format(first.Title),
		}
		for _, l in ipairs(first.Demo) do
			table.insert(lines, l)
		end
		d.met = true
		d.lesson = first.Id
		d.lessonPhase = "practice"
		S.RestaurantService.ApplyApron(player)
		A.UpdateObjective(player)
		A.Dialogue(player, lines)
		A.Demonstrate(plot, first.Recipe)
		return
	end
	if lesson then
		if challenges[player] then
			A.Dialogue(player, { "¡Rápido, mijo! The clock is ticking! ⏱️" })
			return
		end
		if d.lessonPhase == "practice" then
			A.Dialogue(player, { ("Go on, make me one %s. I'll be right here."):format(Config.Recipes[lesson.Recipe].Name), lesson.RuleText })
			return
		end
		-- prove phase: taste the practice dish if you're holding it, then offer the test
		local dish = S.CookingService.GetHand(player)
		local lines = {}
		if dish and dish.Done and dish.Recipe == lesson.Recipe then
			S.CookingService.TakeHand(player)
			if d.tasted ~= lesson.Id then
				d.tasted = lesson.Id
				pay(player, Config.LessonPay.Taste, "Abuela's propina")
			end
			local ok, reason = checkDish(lesson, dish)
			if ok then
				table.insert(lines, "*mmm* ... ¡Qué rico! That tastes like home. 🥹")
			else
				table.insert(lines, "*mmm* ... Not bad, mijo. But: " .. reason)
			end
		end
		table.insert(lines, lesson.Prove)
		A.Dialogue(player, lines, testActions())
		return
	end
	A.Dialogue(player, { pick(Config.AbuelaTips) })
end

----------------------------------------------------------------------
-- Practice and the timed test
----------------------------------------------------------------------
function A.OnCooked(player, dish)
	local d = getData(player)
	local lesson = d and currentLesson(d)
	if not lesson or lesson.Recipe ~= dish.Recipe or d.lessonPhase ~= "practice" then
		return
	end
	d.lessonPhase = "prove"
	pay(player, Config.LessonPay.Practice, "Practice dish")
	A.UpdateObjective(player)
	A.Say(player, "¡Mira nomás! Bring it to me so I can taste it — then I'll give you a little test. 😉")
end

function A.StartChallenge(player)
	local d = getData(player)
	if not d or challenges[player] then
		return
	end
	local lesson, idx = currentLesson(d)
	if not lesson or d.lessonPhase ~= "prove" then
		return
	end
	S.CookingService.TakeHand(player)
	local c = { Lesson = lesson, Index = idx, EndAt = os.clock() + lesson.Time, Made = 0 }
	challenges[player] = c
	A.UpdateObjective(player)
	S.Net.Fire("ChallengeUpdate", player, {
		State = "Active", Title = lesson.Title, Icon = Config.Recipes[lesson.Recipe].Icon,
		Made = 0, Needed = lesson.Count, EndsIn = lesson.Time,
	})
	task.delay(lesson.Time, function()
		if challenges[player] == c then
			challenges[player] = nil
			S.Net.Fire("ChallengeUpdate", player, { State = "Failed" })
			A.UpdateObjective(player)
			A.Say(player, "¡Ay, casi! Almost, mijo. Practice a little more and talk to me when you're ready.")
		end
	end)
end

function A.OnChallengeDish(player, dish)
	local c = challenges[player]
	if not c then
		return
	end
	local ok, reason = checkDish(c.Lesson, dish)
	if not ok then
		S.Net.Fire("ChallengeUpdate", player, {
			State = "Active", Made = c.Made, Needed = c.Lesson.Count, EndsIn = c.EndAt - os.clock(), Message = reason,
		})
		return
	end
	c.Made += 1
	pay(player, Config.LessonPay.TestDish, "Test dish")
	if c.Made < c.Lesson.Count then
		S.Net.Fire("ChallengeUpdate", player, {
			State = "Active", Made = c.Made, Needed = c.Lesson.Count, EndsIn = c.EndAt - os.clock(),
			Message = ("¡Eso! %d/%d"):format(c.Made, c.Lesson.Count),
		})
		return
	end
	challenges[player] = nil
	A.PassLesson(player, c)
end

function A.PassLesson(player, c)
	local d = getData(player)
	local lesson = c.Lesson
	d.recipes[lesson.Recipe] = true
	S.ProgressionService.AddCoins(player, lesson.Reward)
	S.ProgressionService.AddXP(player, lesson.XP)
	S.Net.Fire("ChallengeUpdate", player, { State = "Passed", Title = lesson.Title, Reward = lesson.Reward })
	S.Net.Notify(player, ("Recipe learned: %s %s! +%d 💰"):format(Config.Recipes[lesson.Recipe].Icon, Config.Recipes[lesson.Recipe].Name, lesson.Reward), "unlock")
	local plot = S.RestaurantService.GetOwnedPlot(player)
	local nextLesson = Config.Lessons[c.Index + 1]
	if nextLesson then
		d.lesson = nextLesson.Id
		d.lessonPhase = "practice"
		local lines = { "¡Eso es, mijo! You passed! 🎉", ("Next lesson: %s."):format(nextLesson.Title) }
		for _, l in ipairs(nextLesson.Demo) do
			table.insert(lines, l)
		end
		A.Dialogue(player, lines)
		if plot then
			A.Demonstrate(plot, nextLesson.Recipe)
		end
	else
		d.lesson = ""
		d.graduated = true
		d.lessonPhase = "done"
		if plot then
			S.RestaurantService.ApplyUnlocks(plot)
			plot.NextSpawn = os.clock() + 4
		end
		A.Dialogue(player, {
			"¡Eso es, mijo! You've learned everything I can teach you in this kitchen. 🥹",
			"Now it's time to show everyone what you can do.",
			"Your abuelo's old taco stand is by the gate — I fixed it up for you. Customers will start coming soon!",
			"Read what they order on the bubble over their heads, cook it, and bring it to them. Earn pesos, buy upgrades at the Tienda board.",
			"And come visit me. I'll always have a tip for you. ❤️",
		})
		S.Net.Fire("Effect", player, "Graduated")
	end
	A.UpdateObjective(player)
end

function A.OnPlayerRemoving(player)
	challenges[player] = nil
end

return A
