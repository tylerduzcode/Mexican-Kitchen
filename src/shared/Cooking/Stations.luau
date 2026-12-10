-- Kitchen vocabulary: stations, the cooking methods they run, the client minigames,
-- and the stage kinds a recipe can use. Recipes (Recipes.luau) are built from these,
-- and Validate.luau checks every recipe against them.
local K = {}

-- Client minigames. Params are the step fields the minigame reads; Validate checks them.
K.Minigames = {
	Timing = { Params = { "Speed", "Width" } }, -- stop a moving marker in the green zone
	Pour = { Params = { "Rate", "Width" } }, -- hold to fill, release at the line
	Pick = { Params = { "Pool" } }, -- choose ingredients from a pool (Config.ToppingOrder)
}

-- Cooking methods. A stage names a method; the method decides its default minigame.
K.Methods = {
	Heat = { Name = "Calentar", Minigame = "Timing" }, -- warm on the comal
	Grill = { Name = "Asar", Minigame = "Timing" }, -- grill / flip on the comal
	Boil = { Name = "Hervir", Minigame = "Timing" },
	Ladle = { Name = "Servir caldo", Minigame = "Pour" },
	Pour = { Name = "Servir", Minigame = "Pour" },
	Assemble = { Name = "Armar", Minigame = "Pick" },
}

-- Stations. Methods = what can be done here; Slots = how many dishes can sit here
-- (parked mid-recipe, cooking in the background, or waiting to be picked up).
K.Stations = {
	Grill = {
		Name = "Parrilla", Icon = "🔥", Action = "Cook", Slots = 2,
		Methods = { Heat = true, Grill = true, Boil = true, Ladle = true, Assemble = true },
	},
	Drinks = {
		Name = "Aguas frescas", Icon = "🥛", Action = "Make a drink", Slots = 1,
		Methods = { Pour = true },
	},
}

-- Stage kinds.
--   Skill:      a scored minigame (Timing / Pour)
--   Order:      assemble to the customer's order (Pick); scored when served
--   Quick:      no minigame; done instantly (e.g. "add a tostada on the side")
--   Background: the dish sits in a station slot for Seconds; collect it in time
K.Kinds = { Skill = true, Order = true, Quick = true, Background = true }

-- Upgrades that change a minigame's parameters. Auto-completing a stage with an
-- upgrade is set on the stage itself (AutoWith = "TortillaPress").
K.UpgradeEffects = {
	Espatula = { Minigame = "Timing", Width = 1.1 },
	BetterGrill = { Minigame = "Timing", Width = 1.4, Speed = 0.85 },
	Vitrolero = { Minigame = "Pour", Width = 1.6, Rate = 1.3 },
}

-- Upgrades that add a slot to every station of a type (Config.Upgrades).
K.ExtraSlots = {
	ComalExtra = { Station = "Grill", Slots = 1 },
}

return K
