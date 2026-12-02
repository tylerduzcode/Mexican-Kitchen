-- PantryService: the one place recipes take ingredients from (Recipe.Uses).
-- Stock is unlimited for now, but every dish goes through Has/Consume, so adding
-- real stock, deliveries or shopping later changes only this file.
local PantryService = {}

PantryService.Unlimited = true

-- Can this kitchen cover these uses? Returns ok and the first missing ingredient.
function PantryService.Has(plot, uses)
	if PantryService.Unlimited then
		return true, nil
	end
	local stock = plot.Pantry or {}
	for ing, n in pairs(uses) do
		if (stock[ing] or 0) < n then
			return false, ing
		end
	end
	return true, nil
end

-- Take the ingredients. Call only after Has returned true.
function PantryService.Consume(plot, uses)
	plot.PantryUsed = plot.PantryUsed or {}
	for ing, n in pairs(uses) do
		plot.PantryUsed[ing] = (plot.PantryUsed[ing] or 0) + n
		if not PantryService.Unlimited then
			plot.Pantry[ing] -= n
		end
	end
end

return PantryService
