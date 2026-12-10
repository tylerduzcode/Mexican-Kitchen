-- Abuela's Kitchen: shared tuning and content.
-- Everything a designer might want to tweak lives here.
-- Synced into Studio by Rojo: edit files in the repo, not in Studio.

local Config = {}

Config.MaxLevel = 50
Config.StandBonus = 0.25 -- extra income once the street stand is open
Config.CoopTipBonus = 0.10 -- extra tip when a crew member serves
Config.OwnerCut = 0.25 -- share of a helper's earnings also paid to the kitchen owner
Config.SpawnMin = 6
Config.SpawnMax = 11
Config.PracticeWidthBonus = 1.5 -- practice runs get a wider sweet spot
Config.CustomerRemoveChance = 0 -- chance a customer asks to leave out a removable item ("sin cebolla"); off for now

function Config.XPForLevel(level: number): number
	return 50 + (level - 1) * 30
end

----------------------------------------------------------------------
-- Ingredients
----------------------------------------------------------------------
Config.Toppings = {
	Onion = { Name = "Cebolla", Color = Color3.fromRGB(245, 245, 238) },
	Cilantro = { Name = "Cilantro", Color = Color3.fromRGB(58, 140, 58) },
	SalsaRoja = { Name = "Salsa roja", Color = Color3.fromRGB(196, 40, 30) },
	SalsaVerde = { Name = "Salsa verde", Color = Color3.fromRGB(120, 165, 60) },
	Lime = { Name = "Limón", Color = Color3.fromRGB(150, 205, 70) },
	Lettuce = { Name = "Lechuga", Color = Color3.fromRGB(160, 220, 120) },
	Cheddar = { Name = "Queso cheddar", Color = Color3.fromRGB(250, 170, 40) },
	SourCream = { Name = "Crema agria", Color = Color3.fromRGB(240, 240, 232) },
	Queso = { Name = "Queso Oaxaca", Color = Color3.fromRGB(250, 236, 200) },
	Hongos = { Name = "Hongos", Color = Color3.fromRGB(150, 120, 90) },
	Flor = { Name = "Flor de calabaza", Color = Color3.fromRGB(250, 170, 30) },
	Chicharron = { Name = "Chicharrón prensado", Color = Color3.fromRGB(170, 100, 60) },
	Rabano = { Name = "Rábano", Color = Color3.fromRGB(222, 60, 96) },
	Oregano = { Name = "Orégano", Color = Color3.fromRGB(112, 132, 62) },
	ChilePiquin = { Name = "Chile piquín", Color = Color3.fromRGB(190, 40, 20) },
	Tostada = { Name = "Tostada", Color = Color3.fromRGB(232, 190, 110) },
}

Config.ToppingOrder = {
	Taco = { "Onion", "Cilantro", "SalsaRoja", "SalsaVerde", "Lime", "Lettuce", "Cheddar", "SourCream" },
	Quesadilla = { "Queso", "Hongos", "Flor", "Chicharron" },
	Pozole = { "Lettuce", "Rabano", "Onion", "Oregano", "Lime", "ChilePiquin", "Tostada" },
}

----------------------------------------------------------------------
-- Recipes live in Cooking/Recipes.luau (stages, stations, unlock + teach,
-- customer order rules). Config re-exports them for everything else.
----------------------------------------------------------------------
local RecipeData = require(script.Parent:WaitForChild("Cooking"):WaitForChild("Recipes"))
Config.Recipes = RecipeData.Recipes
Config.RecipeOrder = RecipeData.Order
-- Abuela's talk when she teaches pozole (Recipes.Pozole.Teach.Talk)
Config.PozoleLesson = {
	"¡Mijo! You're cooking like a real chef now. Time for my special: pozole rojo. 🍲",
	"Cook the maíz pozolero until it blooms open like a flower, then ladle in the red chile broth.",
	"On top: lechuga, rábano, cebolla, orégano and a squeeze of limón — whatever the customer asks for. Some like chile piquín or a tostada on the side.",
	"Pozole is for celebrations, so make every bowl count! You'll find it at the grill. ❤️",
}

----------------------------------------------------------------------
-- Abuela's lessons (Chapter 1). Each lesson: Abuela demonstrates,
-- you practice once, then you prove it against the clock. Lesson Ids are saved
-- (data.lesson), so the list can grow or be reordered without breaking saves.
----------------------------------------------------------------------
Config.Lessons = {
	{
		Id = "taco", -- stable: saved in player data
		Recipe = "Taco",
		Title = "Abuela's Carne Asada Tacos",
		Count = 3,
		Time = 90,
		MinQuality = 60,
		Reward = 100,
		XP = 60,
		Required = { "Onion", "Cilantro", "Lime" },
		RequireOneOf = { "SalsaRoja", "SalsaVerde" },
		Forbidden = { "Lettuce", "Cheddar", "SourCream" },
		Demo = {
			"Watch me, mijo. First the tortilla — corn, never flour for this one. Warm it on the comal until it puffs a little.",
			"Then the carne asada. You flip it ONE time, at the right moment. Not too early, not too late.",
			"Then the toppings: diced onion, cilantro, a squeeze of limón and your salsa. That's a real street taco.",
			"Now you try. Go to the grill 🔥 and make me one.",
		},
		Prove = "Now prove it: 3 tacos in 90 seconds. Onion, cilantro, limón and a salsa on every one. ¿Listo?",
		RuleText = "Street taco = Cebolla + Cilantro + Limón + a salsa. No lechuga, cheddar or crema agria.",
	},
	{
		Id = "quesadilla", -- stable: saved in player data
		Recipe = "Quesadilla",
		Title = "Quesadillas de Abuela",
		Count = 2,
		Time = 60,
		MinQuality = 60,
		Reward = 100,
		XP = 60,
		Required = { "Queso" },
		Forbidden = {},
		Demo = {
			"Now quesadillas. Fold the tortilla over the filling and cook it on the comal.",
			"Queso Oaxaca melts beautifully. Fun fact: in Mexico City, you have to ASK for cheese — sometimes it comes without!",
			"Flip it when it's golden. Go on, try one at the grill.",
		},
		Prove = "Show me 2 quesadillas with queso Oaxaca in 60 seconds. ¡Ándale!",
		RuleText = "Every quesadilla needs Queso Oaxaca.",
	},
	{
		Id = "horchata", -- stable: saved in player data
		Recipe = "Horchata",
		Title = "Horchata Fresca",
		Count = 3,
		Time = 45,
		MinQuality = 60,
		Reward = 100,
		XP = 60,
		Demo = {
			"Last one: horchata. Rice, cinnamon, a little vanilla and sugar — I already made the big jar.",
			"Pour slowly and stop right at the line. A good agua fresca never spills.",
			"Go to the drinks counter 🥛 and pour me a glass.",
		},
		Prove = "Pour 3 perfect glasses in 45 seconds, mijo.",
		RuleText = "Stop pouring at the line.",
	},
}

Config.LessonById = {}
for i, l in ipairs(Config.Lessons) do
	Config.LessonById[l.Id] = l
	l.Index = i
end
-- Saves from before lesson Ids stored the lesson as an index (data.tutorial) into this
-- original order. Only used once per old save to find the lesson Id. Never edit.
Config.LegacyLessonOrder = { "taco", "quesadilla", "horchata" }

----------------------------------------------------------------------
-- Progression loop: cook → earn → buy something NEW → cook more and earn more.
-- Early items are cheap so every early dish pays for one or two of them.
----------------------------------------------------------------------

-- Abuela pays for every lesson dish, so the first minutes always earn something.
Config.LessonPay = {
	Practice = { Coins = 20, XP = 10 }, -- your practice dish is done
	Taste = { Coins = 15, XP = 0 }, -- Abuela tastes it (once per lesson)
	TestDish = { Coins = 10, XP = 5 }, -- every dish that counts in a timed test
}

-- Tip jar (Alcancía upgrades): coins per minute while someone works the kitchen.
Config.TipJar = {
	Rate = 8, Cap = 60, -- Alcancia
	BigRate = 20, BigCap = 200, -- AlcanciaGrande
}

-- Upgrades (Tienda). Ids are saved (data.upgrades), so never rename one.
--   Category   Cocina | Comedor | Puesto | Mascotas (which Tienda section)
--   Requires   another upgrade you must own first
--   NeedsStand only once your street stand is open (after Abuela's lessons)
--   Tips / Patience / Spawn   kitchen bonuses: +tips, +customer patience,
--              customers arrive faster (all fractions, they add up)
-- Minigame effects live in Cooking/Stations.luau (UpgradeEffects); auto steps
-- on the recipe stage (AutoWith).
Config.UpgradeCategories = {
	{ Id = "Cocina", Name = "🍳 Cocina", Desc = "Tools that make cooking easier" },
	{ Id = "Comedor", Name = "🪑 Comedor", Desc = "Make customers happier" },
	{ Id = "Puesto", Name = "🌮 Puesto", Desc = "New ways to earn and new customers" },
	{ Id = "Mascotas", Name = "🐾 Mascotas", Desc = "Room for more pets" },
}
Config.Upgrades = {
	-- Cocina
	{ Id = "Espatula", Category = "Cocina", Name = "Espátula de acero", Desc = "Flip like a pro: the green zone on every timing bar is 10% bigger.", Cost = 15, Level = 1 },
	{ Id = "BetterGrill", Category = "Cocina", Name = "Parrilla mejorada", Desc = "Bigger sweet spot and a slower flip timer on every grill.", Cost = 30, Level = 1 },
	{ Id = "Vitrolero", Category = "Cocina", Name = "Vitrolero grande", Desc = "A big drink jar: wider pour line and faster pouring.", Cost = 80, Level = 2 },
	{ Id = "TortillaPress", Category = "Cocina", Name = "Prensa de tortillas", Desc = "Perfect tortillas every time. Skips the tortilla step.", Cost = 150, Level = 3 },
	{ Id = "ComalExtra", Category = "Cocina", Name = "Comal extra", Desc = "Every grill holds one more dish, so you can keep food warm while you serve.", Cost = 220, Level = 4 },
	-- Comedor
	{ Id = "Sillas", Category = "Comedor", Name = "Sillas de colores", Desc = "Chairs at every table. Customers wait 10% longer.", Cost = 25, Level = 1, Patience = 0.10 },
	{ Id = "PapelPicado", Category = "Comedor", Name = "Papel picado", Desc = "Festive decorations. Customers tip 5% more.", Cost = 45, Level = 1, Tips = 0.05 },
	{ Id = "ExtraTable1", Category = "Comedor", Name = "Mesa extra", Desc = "One more table: one more customer at a time, and they come 10% faster.", Cost = 70, Level = 2, Spawn = 0.10 },
	{ Id = "Macetas", Category = "Comedor", Name = "Macetas", Desc = "Potted plants and flowers. Customers tip 5% more.", Cost = 110, Level = 3, Tips = 0.05 },
	{ Id = "ExtraTable2", Category = "Comedor", Name = "Otra mesa más", Desc = "A fourth table for the lunch rush. Customers come 10% faster.", Cost = 200, Level = 4, Spawn = 0.10 },
	{ Id = "Luces", Category = "Comedor", Name = "Luces de fiesta", Desc = "Strings of lights over the patio. Customers wait 15% longer.", Cost = 320, Level = 5, Patience = 0.15 },
	{ Id = "Pinata", Category = "Comedor", Name = "Piñata", Desc = "A star piñata over the patio. Customers tip 10% more.", Cost = 450, Level = 6, Tips = 0.10 },
	{ Id = "Mariachi", Category = "Comedor", Name = "Mariachi", Desc = "A mariachi plays for your customers: +10% tips and they wait 10% longer.", Cost = 900, Level = 8, Tips = 0.10, Patience = 0.10 },
	-- Puesto
	{ Id = "Alcancia", Category = "Puesto", Name = "Alcancía de propinas", Desc = "A tip jar on your stand fills up while you work. Press E on it to collect.", Cost = 60, Level = 2, NeedsStand = true },
	{ Id = "Letrero", Category = "Puesto", Name = "Letrero luminoso", Desc = "A glowing ¡ABIERTO! sign. Customers arrive 15% faster.", Cost = 130, Level = 3, NeedsStand = true, Spawn = 0.15 },
	{ Id = "MesaFamiliar", Category = "Puesto", Name = "Mesa familiar", Desc = "Families start visiting: they order 3 dishes and pay 25% more.", Cost = 350, Level = 5, NeedsStand = true },
	{ Id = "AlcanciaGrande", Category = "Puesto", Name = "Alcancía grande", Desc = "The tip jar fills 2.5× faster and holds up to 200 💰.", Cost = 400, Level = 6, Requires = "Alcancia" },
	{ Id = "GuiaTuristica", Category = "Puesto", Name = "Guía turística", Desc = "Tourists start visiting! They order Tex-Mex tacos and tip double.", Cost = 600, Level = 7, NeedsStand = true },
	-- Mascotas
	{ Id = "CasitaMascotas", Category = "Mascotas", Name = "Casita para mascotas", Desc = "Bring 2 pets at once. Their bonuses add up.", Cost = 350, Level = 5 },
}
Config.UpgradeById = {}
for _, u in ipairs(Config.Upgrades) do
	Config.UpgradeById[u.Id] = u
end

-- Pets follow you around and boost what YOU earn from customers.
-- Ids are saved (data.pets / data.petsOn). Bonus: Coins / Tips / XP fractions.
Config.Pets = {
	{ Id = "Chihuahua", Name = "Chispa la chihuahua", Desc = "Tiny, loud and lucky. +10% tips.", Cost = 40, Level = 1, Bonus = { Tips = 0.10 }, Color = Color3.fromRGB(214, 164, 108) },
	{ Id = "Gato", Name = "Michi el gato", Desc = "Naps on the warm comal. +10% XP.", Cost = 120, Level = 2, Bonus = { XP = 0.10 }, Color = Color3.fromRGB(240, 150, 60) },
	{ Id = "Xolo", Name = "Xólotl el xoloitzcuintle", Desc = "Mexico's ancient hairless dog. +10% coins.", Cost = 300, Level = 4, Bonus = { Coins = 0.10 }, Color = Color3.fromRGB(70, 66, 72) },
	{ Id = "Guacamaya", Name = "Paquito la guacamaya", Desc = "A chatty scarlet macaw. +15% tips and +5% XP.", Cost = 650, Level = 6, Bonus = { Tips = 0.15, XP = 0.05 }, Color = Color3.fromRGB(214, 36, 40) },
	{ Id = "Ajolote", Name = "Ajolotito", Desc = "A rare axolotl from Xochimilco, floating in its bubble. +20% coins and +10% XP.", Cost = 1500, Level = 9, Bonus = { Coins = 0.20, XP = 0.10 }, Color = Color3.fromRGB(250, 160, 190) },
}
Config.PetById = {}
for _, p in ipairs(Config.Pets) do
	Config.PetById[p.Id] = p
end
Config.PetSlots = 1 -- +1 with CasitaMascotas

-- Metas: goals with coin rewards, claimed in the Tienda. Ids are saved (data.metas =
-- tiers claimed). Stat = a counter in data.stats (recipe ids count dishes cooked);
-- Calc = upgrades | pets | level. Goals and Rewards line up tier by tier.
Config.Metas = {
	{ Id = "served", Name = "Clientes felices", Desc = "Serve customers", Stat = "served", Goals = { 5, 25, 100, 250, 600, 1500 }, Rewards = { 30, 90, 250, 500, 1000, 2000 } },
	{ Id = "cooked", Name = "Manos a la obra", Desc = "Cook dishes", Stat = "cooked", Goals = { 10, 50, 150, 400, 1000 }, Rewards = { 25, 80, 200, 450, 900 } },
	{ Id = "perfect", Name = "¡Perfecto!", Desc = "Cook dishes at 90% or better", Stat = "perfect", Goals = { 3, 15, 50, 150, 400 }, Rewards = { 30, 100, 250, 500, 1000 } },
	{ Id = "tacos", Name = "Taquero", Desc = "Cook tacos", Stat = "Taco", Goals = { 10, 50, 200, 500 }, Rewards = { 30, 120, 350, 800 } },
	{ Id = "quesadillas", Name = "Rey de la quesadilla", Desc = "Cook quesadillas", Stat = "Quesadilla", Goals = { 10, 50, 200 }, Rewards = { 30, 120, 350 } },
	{ Id = "horchata", Name = "Aguas frescas", Desc = "Pour horchatas", Stat = "Horchata", Goals = { 10, 50, 200 }, Rewards = { 30, 120, 350 } },
	{ Id = "pozole", Name = "Día de fiesta", Desc = "Cook pozole", Stat = "Pozole", Goals = { 5, 25, 100 }, Rewards = { 50, 150, 400 } },
	{ Id = "critics", Name = "Cinco chiles", Desc = "Impress food critics (80% or better)", Stat = "critics", Goals = { 1, 5, 20, 50 }, Rewards = { 60, 200, 500, 1000 } },
	{ Id = "families", Name = "Para toda la familia", Desc = "Serve a family their whole order", Stat = "families", Goals = { 1, 10, 40, 100 }, Rewards = { 80, 250, 600, 1200 } },
	{ Id = "jar", Name = "Alcancía llena", Desc = "Collect coins from your tip jar", Stat = "jar", Goals = { 100, 500, 2000, 8000 }, Rewards = { 40, 150, 400, 1000 } },
	{ Id = "upgrades", Name = "Mi cocina", Desc = "Own upgrades", Calc = "upgrades", Goals = { 3, 8, 13, 19 }, Rewards = { 40, 150, 400, 1000 } },
	{ Id = "pets", Name = "Amigos peludos", Desc = "Adopt pets", Calc = "pets", Goals = { 1, 3, 5 }, Rewards = { 30, 200, 800 } },
	{ Id = "level", Name = "Chef en ascenso", Desc = "Reach level", Calc = "level", Goals = { 3, 5, 8, 12, 20 }, Rewards = { 50, 150, 400, 800, 1500 } },
}
Config.MetaById = {}
for _, m in ipairs(Config.Metas) do
	Config.MetaById[m.Id] = m
end

Config.Aprons = {
	{ Id = "Rojo", Name = "Rojo de Abuela", Color = Color3.fromRGB(200, 40, 45), Trim = Color3.fromRGB(255, 255, 255), Cost = 0, Level = 1 },
	{ Id = "Verde", Name = "Verde nopal", Color = Color3.fromRGB(40, 140, 70), Trim = Color3.fromRGB(255, 255, 255), Cost = 40, Level = 1 },
	{ Id = "Rosa", Name = "Rosa mexicano", Color = Color3.fromRGB(228, 0, 124), Trim = Color3.fromRGB(255, 220, 240), Cost = 40, Level = 1 },
	{ Id = "Talavera", Name = "Azul talavera", Color = Color3.fromRGB(38, 78, 168), Trim = Color3.fromRGB(255, 255, 255), Cost = 80, Level = 2 },
	{ Id = "Morado", Name = "Morado jacaranda", Color = Color3.fromRGB(130, 70, 170), Trim = Color3.fromRGB(240, 220, 255), Cost = 120, Level = 3 },
	{ Id = "Dorado", Name = "Mandil dorado", Color = Color3.fromRGB(230, 180, 60), Trim = Color3.fromRGB(120, 60, 20), Cost = 500, Level = 5, Material = "Foil" },
}
Config.ApronById = {}
for _, a in ipairs(Config.Aprons) do
	Config.ApronById[a.Id] = a
end

-- Hats (worn on the head; "None" takes it off)
Config.Hats = {
	{ Id = "None", Name = "Sin sombrero", Desc = "Just your own hair, mijo.", Color = Color3.fromRGB(200, 200, 200), Cost = 0, Level = 1 },
	{ Id = "VivaMexico", Name = "Sombrero ¡Viva México!", Desc = "Straw sombrero in green, white and red. ¡Viva México!", Color = Color3.fromRGB(200, 40, 40), Cost = 150, Level = 2 },
}
Config.HatById = {}
for _, h in ipairs(Config.Hats) do
	Config.HatById[h.Id] = h
end

-- Jerseys (worn over the torso and upper arms; "None" takes it off)
Config.Jerseys = {
	{ Id = "None", Name = "Sin camiseta", Desc = "Your everyday clothes.", Color = Color3.fromRGB(200, 200, 200), Cost = 0, Level = 1 },
	{ Id = "Verde", Name = "Camiseta Verde", Desc = "Green fútbol jersey with red trim and an Aztec sun-stone pattern. ¡Vamos!", Color = Color3.fromRGB(22, 104, 64), Cost = 200, Level = 3 },
}
Config.JerseyById = {}
for _, j in ipairs(Config.Jerseys) do
	Config.JerseyById[j.Id] = j
end

----------------------------------------------------------------------
-- Customers
----------------------------------------------------------------------
Config.CustomerTypes = {
	Regular = { Label = "", Patience = 80, TipMult = 1, Weight = 70, MinLevel = 1 },
	Impatient = { Label = "Impaciente 😤", Patience = 45, TipMult = 1.4, Weight = 20, MinLevel = 2 },
	Critic = { Label = "Crítica 📝", Patience = 100, TipMult = 1, Weight = 10, MinLevel = 3 },
	-- Unlocked by Puesto upgrades (Requires). Items = dishes ordered; PayMult = coin bonus.
	Family = { Label = "Familia 👨‍👩‍👧", Patience = 130, TipMult = 1.2, Weight = 15, MinLevel = 1, Requires = "MesaFamiliar", Items = 3, PayMult = 1.25 },
	Tourist = { Label = "Turista 📸", Patience = 90, TipMult = 2, Weight = 15, MinLevel = 1, Requires = "GuiaTuristica", American = true },
}

Config.CustomerNames = {
	"Don Memo", "Doña Lupe", "Paco", "Lucía", "Chuy", "Rosa", "Toño", "Marisol", "Beto",
	"Fernanda", "Nacho", "Gaby", "Héctor", "Ximena", "Rigo", "Pati", "Lalo", "Itzel",
}
Config.AmericanNames = { "Primo Kevin (Texas)", "Tourist Brad", "Cousin Ashley (Ohio)" }

Config.Skin = {
	Color3.fromRGB(234, 192, 160), Color3.fromRGB(205, 150, 110), Color3.fromRGB(176, 120, 84),
	Color3.fromRGB(140, 92, 62), Color3.fromRGB(105, 70, 48),
}
Config.Shirts = {
	Color3.fromRGB(214, 69, 65), Color3.fromRGB(40, 160, 160), Color3.fromRGB(245, 190, 50),
	Color3.fromRGB(232, 92, 150), Color3.fromRGB(59, 110, 200), Color3.fromRGB(245, 245, 240),
	Color3.fromRGB(90, 160, 80),
}
Config.Pants = {
	Color3.fromRGB(50, 60, 90), Color3.fromRGB(70, 50, 40), Color3.fromRGB(30, 30, 35), Color3.fromRGB(110, 100, 80),
}
Config.Hair = {
	Color3.fromRGB(25, 20, 18), Color3.fromRGB(60, 40, 28), Color3.fromRGB(100, 70, 40), Color3.fromRGB(140, 140, 140),
}

Config.Lines = {
	Arrive = { "¡Buenas! What's good today?", "¡Qué hambre! I'm so hungry.", "I heard the tacos here are the best.", "¡Hola! One order, please." },
	Happy = { "¡Qué rico! 😋", "¡Delicioso!", "Just like my abuela's!", "¡Está buenísimo!", "¡Eso! 10 out of 10." },
	Ok = { "Not bad.", "Está bien.", "Could use a little more love.", "Mmm... okay." },
	Bad = { "Hmm... ¿esto qué es?", "Abuela would NOT approve.", "I'll... eat it, I guess." },
	Impatient = { "BRO WHERE IS MY FOOD?", "¿Ya mero? I'm starving!", "Bro... the tacos... 😩", "Hello?? ¿Mi comida?" },
	Leave = { "Forget it, I'm going to the tamales lady.", "¡Me voy! Too slow.", "Too slow, compa. Adiós." },
	CriticGood = { "Magnífico. Five chiles. 🌶️🌶️🌶️🌶️🌶️", "Exquisite. This kitchen has soul.", "Perfection. I'm writing about this." },
	CriticBad = { "Two chiles. Abuela would weep. 🌶️🌶️", "Disappointing. I expected more.", "Hmm. Not review-worthy." },
}

Config.AbuelaTips = {
	"Real street tacos use small corn tortillas — sometimes two stacked, so they don't break.",
	"Tacos al pastor come from the shawarma that Lebanese immigrants brought to Mexico. Food travels, mijo!",
	"In Mexico City, quesadillas don't always come with cheese. ¡Tienes que pedirlo!",
	"Horchata in Mexico is made with rice, cinnamon and a little vanilla.",
	"Agua de jamaica is made from dried hibiscus flowers. Very refreshing when it's hot.",
	"Queso Oaxaca is wound up like a ball of yarn. It melts like a dream.",
	"Flor de calabaza is squash blossom — a favorite quesadilla filling in central Mexico.",
	"Hard-shell tacos with lettuce and cheddar are a Tex-Mex tradition. Different family, same love for tacos!",
	"Never rush the comal, mijo. Good food takes love... and a little speed when it's busy.",
	"I'm so proud of you. Your abuelo would have loved your tacos.",
	"Pozole is a celebration soup — we make it for Independence Day and New Year's.",
}

return Config
