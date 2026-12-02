-- Dish quality. Pure functions, so the server computes them and the client can explain them.
--   Each scored stage gives 0-100 and maybe a mistake:
--     Minor  (score < 75)  — it shows in the score, nothing else
--     Major  (score < 60, a spilled pour, a late pickup) — counts against the dish
--     Severe (stage.SevereBelow, or badly burnt in the background) — ruins the dish
--   Cook quality = weighted average of scored stages; 0 if any severe mistake.
--   Served quality = cook quality, averaged 50/50 with how well the picks match the order.
local Q = {}

Q.MinorBelow = 75
Q.MajorBelow = 60

Q.Labels = {
	Minor = "Pequeño error",
	Major = "Error grave",
	Severe = "¡Arruinado!",
}

-- flags: { Overflow = true } (pour spilled), { Severe = true } (forced, e.g. burnt)
function Q.Classify(stage, score, flags)
	flags = flags or {}
	if flags.Severe or (stage.SevereBelow and score < stage.SevereBelow) then
		return "Severe"
	end
	if flags.Overflow or score < Q.MajorBelow then
		return "Major"
	end
	if score < Q.MinorBelow then
		return "Minor"
	end
	return nil
end

-- results: [stageIndex] = { Score = n?, Mistake = severity? }
-- Returns quality (0-100) and whether the dish is ruined.
function Q.CookQuality(recipe, results)
	local sum, weight = 0, 0
	for i, stage in ipairs(recipe.Stages) do
		local res = results[i]
		if res then
			if res.Mistake == "Severe" then
				return 0, true
			end
			if res.Score then
				local w = stage.Weight or 1
				sum += res.Score * w
				weight += w
			end
		end
	end
	if weight == 0 then
		return 100, false
	end
	return sum / weight, false
end

-- How well a dish's picks match one ordered item (item.Picks is a set, item.PickList a list).
function Q.PickScore(item, picks)
	local total = #item.PickList
	if total == 0 then
		return 100
	end
	local correct, wrong = 0, 0
	for k in pairs(picks) do
		if item.Picks[k] then
			correct += 1
		else
			wrong += 1
		end
	end
	return math.clamp(100 * correct / total - 25 * wrong, 0, 100)
end

function Q.ServedQuality(cookQuality, item, pickScore)
	if #item.PickList > 0 then
		return cookQuality * 0.5 + pickScore * 0.5
	end
	return cookQuality
end

return Q
