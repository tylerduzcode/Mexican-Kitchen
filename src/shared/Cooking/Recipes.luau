-- Recipes. IDs are stable: they are saved in player data (recipes, stats, mastery),
-- so never rename one. Fields:
--   Name, Icon, Coins, XP     display + base payout
--   MinSeconds                anti-cheat: least active cooking time for the whole dish
--   Model                     dish model builder (server DishModels)
--   Uses                      pantry ingredients consumed when the dish is started
--   Unlock                    WHEN it becomes available: { Level = n, Graduated = bool }
--   Teach                     WHO teaches it and how: { Mentor, Lesson = lessonId } (a
--                             chapter lesson) or { Mentor, Talk = Config key } (a talk)
--   Stages                    in order. Each: Id, Kind (Stations.Kinds), Method
--                             (Stations.Methods), Station (Stations.Stations), Label, Hint,
--                             the minigame's params, optional Weight (quality weight,
--                             default 1), AutoWith (upgrade that auto-completes it),
--                             SevereBelow (score under this ruins the dish),
--                             Seconds/Window (Background only)
--   Order                     what customers can ask for: Pool (Config.ToppingOrder) and
--                             Variants of Base / Choice / Optional / Removable items.
--                             Customer preferences (which variant, "sin cebolla")
--                             live with the customers, not here.
local Recipes = {}

Recipes.Taco = {
	Name = "Taco de asada",
	Icon = "🌮",
	Coins = 12,
	XP = 22,
	MinSeconds = 2.5,
	Model = "Taco",
	Uses = { Tortilla = 1, CarneAsada = 1 },
	Unlock = { Level = 1 },
	Teach = { Mentor = "Abuela", Lesson = "taco" },
	Stages = {
		{ Id = "Tortilla", Kind = "Skill", Method = "Heat", Station = "Grill", Label = "Calienta la tortilla", Hint = "Warm the corn tortilla on the comal.", Speed = 0.8, Width = 0.24, AutoWith = "TortillaPress" },
		{ Id = "Meat", Kind = "Skill", Method = "Grill", Station = "Grill", Label = "Voltea la carne asada", Hint = "Flip the steak at the perfect moment.", Speed = 1.1, Width = 0.18 },
		{ Id = "Toppings", Kind = "Order", Method = "Assemble", Station = "Grill", Label = "Ponle los toppings", Hint = "Add exactly what was ordered.", Pool = "Taco" },
	},
	Order = {
		Pool = "Taco",
		Default = "Street",
		Variants = {
			Street = {
				Base = { "Onion", "Cilantro" },
				Choice = { { "SalsaRoja", "SalsaVerde" } },
				Optional = { { "Lime", 0.5 } },
				Removable = { "Onion", "Cilantro" },
			},
			TexMex = { Base = { "Lettuce", "Cheddar", "SourCream" } },
		},
	},
}

Recipes.Quesadilla = {
	Name = "Quesadilla",
	Icon = "🧀",
	Coins = 16,
	XP = 28,
	MinSeconds = 2,
	Model = "Quesadilla",
	Uses = { Tortilla = 1 },
	Unlock = { Level = 1 },
	Teach = { Mentor = "Abuela", Lesson = "quesadilla" },
	Stages = {
		{ Id = "Filling", Kind = "Order", Method = "Assemble", Station = "Grill", Label = "Elige el relleno", Hint = "Choose the filling that was ordered.", Pool = "Quesadilla" },
		{ Id = "Flip", Kind = "Skill", Method = "Grill", Station = "Grill", Label = "Voltea la quesadilla", Hint = "Flip it when it's golden.", Speed = 1.0, Width = 0.2 },
	},
	Order = {
		Pool = "Quesadilla",
		Default = "Classic",
		Variants = {
			Classic = {
				Choice = { { "Queso", "Hongos", "Flor", "Chicharron" } },
				Optional = { { "Queso", 0.5 } },
			},
		},
	},
}

-- Taught by Abuela after Chapter 1, once you reach Unlock.Level.
Recipes.Pozole = {
	Name = "Pozole rojo",
	Icon = "🍲",
	Coins = 22,
	XP = 36,
	MinSeconds = 3,
	Model = "Pozole",
	Uses = { Hominy = 1, CaldoRojo = 1 },
	Unlock = { Level = 4, Graduated = true },
	Teach = { Mentor = "Abuela", Talk = "PozoleLesson" },
	Stages = {
		{ Id = "Hominy", Kind = "Skill", Method = "Boil", Station = "Grill", Label = "Cuece el maíz pozolero", Hint = "Stop when the hominy blooms open.", Speed = 0.9, Width = 0.2 },
		{ Id = "Broth", Kind = "Skill", Method = "Ladle", Station = "Grill", Label = "Sirve el caldo rojo", Hint = "Hold to ladle the broth, let go at the line.", Rate = 0.55, Width = 0.15 },
		{ Id = "Garnish", Kind = "Order", Method = "Assemble", Station = "Grill", Label = "Ponle la guarnición", Hint = "Add the garnishes that were ordered.", Pool = "Pozole" },
	},
	Order = {
		Pool = "Pozole",
		Default = "Rojo",
		Variants = {
			Rojo = {
				Base = { "Lettuce", "Rabano" },
				Optional = { { "Onion", 0.6 }, { "Oregano", 0.5 }, { "Lime", 0.5 }, { "ChilePiquin", 0.3 }, { "Tostada", 0.3 } },
				Removable = { "Lettuce", "Rabano" },
			},
		},
	},
}

Recipes.Horchata = {
	Name = "Horchata",
	Icon = "🥛",
	Coins = 7,
	XP = 12,
	MinSeconds = 1,
	Model = "Horchata",
	Uses = { Horchata = 1 },
	Unlock = { Level = 1 },
	Teach = { Mentor = "Abuela", Lesson = "horchata" },
	Stages = {
		{ Id = "Pour", Kind = "Skill", Method = "Pour", Station = "Drinks", Label = "Sirve la horchata", Hint = "Hold to pour, let go at the line.", Rate = 0.5, Width = 0.14 },
	},
	Order = { Default = "Glass", Variants = { Glass = {} } },
}

-- Picker / menu order.
local Order = { "Taco", "Quesadilla", "Pozole", "Horchata" }

-- Derived fields, so older code can keep asking "which station?" and "which pool?".
for id, r in pairs(Recipes) do
	r.Id = id
	r.Station = r.Stages[1] and r.Stages[1].Station
	r.Pool = r.Order and r.Order.Pool
end

return { Recipes = Recipes, Order = Order }
