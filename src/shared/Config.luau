-- Abuela's Kitchen: shared tuning and content.
-- Everything a designer might want to tweak lives here.
-- Synced into Studio by Rojo: edit files in the repo, not in Studio.

local Config = {}

Config.MaxLevel = 50
Config.StandBonus = 0.25 -- extra income once the street stand is open
Config.DecorTipBonus = 0.05 -- each decoration upgrade adds this much to tips
Config.CoopTipBonus = 0.10 -- extra tip when a crew member serves
Config.OwnerCut = 0.25 -- share of a helper's earnings also paid to the kitchen owner
Config.SpawnMin = 6
Config.SpawnMax = 11
Config.PracticeWidthBonus = 1.5 -- practice runs get a wider sweet spot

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
-- Recipes. Steps are the cooking minigames, in order.
--   Timing: stop a moving marker inside the green zone (Speed = sweeps/sec, Width = zone size 0..1)
--   Pour:   hold to fill, let go at the line (Rate = fill/sec, Width = band size)
--   Pick:   choose toppings/fillings from a pool
----------------------------------------------------------------------
Config.Recipes = {
	Taco = {
		Name = "Taco de asada",
		Icon = "🌮",
		Station = "Grill",
		Pool = "Taco",
		Coins = 12,
		XP = 22,
		MinSeconds = 2.5,
		Steps = {
			{ Kind = "Timing", Id = "Tortilla", Label = "Calienta la tortilla", Hint = "Warm the corn tortilla on the comal.", Speed = 0.8, Width = 0.24 },
			{ Kind = "Timing", Id = "Meat", Label = "Voltea la carne asada", Hint = "Flip the steak at the perfect moment.", Speed = 1.1, Width = 0.18 },
			{ Kind = "Pick", Id = "Toppings", Label = "Ponle los toppings", Hint = "Add exactly what was ordered.", Pool = "Taco" },
		},
	},
	Quesadilla = {
		Name = "Quesadilla",
		Icon = "🧀",
		Station = "Grill",
		Pool = "Quesadilla",
		Coins = 16,
		XP = 28,
		MinSeconds = 2,
		Steps = {
			{ Kind = "Pick", Id = "Filling", Label = "Elige el relleno", Hint = "Choose the filling that was ordered.", Pool = "Quesadilla" },
			{ Kind = "Timing", Id = "Flip", Label = "Voltea la quesadilla", Hint = "Flip it when it's golden.", Speed = 1.0, Width = 0.2 },
		},
	},
	Horchata = {
		Name = "Horchata",
		Icon = "🥛",
		Station = "Drinks",
		Coins = 7,
		XP = 12,
		MinSeconds = 1,
		Steps = {
			{ Kind = "Pour", Id = "Pour", Label = "Sirve la horchata", Hint = "Hold to pour, let go at the line.", Rate = 0.5, Width = 0.14 },
		},
	},
	-- Taught by Abuela after Chapter 1, once you reach UnlockLevel.
	Pozole = {
		Name = "Pozole rojo",
		Icon = "🍲",
		Station = "Grill",
		Pool = "Pozole",
		Coins = 22,
		XP = 36,
		MinSeconds = 3,
		UnlockLevel = 4,
		Steps = {
			{ Kind = "Timing", Id = "Hominy", Label = "Cuece el maíz pozolero", Hint = "Stop when the hominy blooms open.", Speed = 0.9, Width = 0.2 },
			{ Kind = "Pour", Id = "Broth", Label = "Sirve el caldo rojo", Hint = "Hold to ladle the broth, let go at the line.", Rate = 0.55, Width = 0.15 },
			{ Kind = "Pick", Id = "Garnish", Label = "Ponle la guarnición", Hint = "Add the garnishes that were ordered.", Pool = "Pozole" },
		},
	},
}
Config.RecipeOrder = { "Taco", "Quesadilla", "Pozole", "Horchata" }
Config.PozoleLesson = {
	"¡Mijo! You're cooking like a real chef now. Time for my special: pozole rojo. 🍲",
	"Cook the maíz pozolero until it blooms open like a flower, then ladle in the red chile broth.",
	"On top: lechuga, rábano, cebolla, orégano and a squeeze of limón — whatever the customer asks for. Some like chile piquín or a tostada on the side.",
	"Pozole is for celebrations, so make every bowl count! You'll find it at the grill. ❤️",
}

----------------------------------------------------------------------
-- Abuela's lessons (Chapter 1). Each lesson: Abuela demonstrates,
-- you practice once, then you prove it against the clock.
----------------------------------------------------------------------
Config.Lessons = {
	{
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

----------------------------------------------------------------------
-- Upgrades (bought at the Tienda board). Ordered by level.
----------------------------------------------------------------------
Config.Upgrades = {
	{ Id = "BetterGrill", Name = "Parrilla mejorada", Desc = "Bigger sweet spot and a slower flip timer on every grill.", Cost = 60, Level = 1 },
	{ Id = "ExtraTable1", Name = "Mesa extra", Desc = "One more table means one more customer at a time.", Cost = 120, Level = 2 },
	{ Id = "PapelPicado", Name = "Papel picado", Desc = "Festive decorations. Customers tip 5% more.", Cost = 90, Level = 2 },
	{ Id = "TortillaPress", Name = "Prensa de tortillas", Desc = "Perfect tortillas every time. Skips the tortilla step.", Cost = 180, Level = 3 },
	{ Id = "ExtraTable2", Name = "Otra mesa más", Desc = "A fourth table for the lunch rush.", Cost = 260, Level = 4 },
	{ Id = "Macetas", Name = "Macetas", Desc = "Potted plants and flowers. Customers tip 5% more.", Cost = 150, Level = 4 },
	{ Id = "Vitrolero", Name = "Vitrolero grande", Desc = "A big drink jar: wider pour line and faster pouring.", Cost = 200, Level = 5 },
}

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
