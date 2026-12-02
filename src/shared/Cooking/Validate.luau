-- Recipe data validation. Run at server start (fatal in Studio, warnings live) so
-- missing ingredients, unknown stations, unsupported methods and broken model
-- references are caught while developing. Returns a list of error strings.
--
-- Validate.Run({
--   Config = Config,            -- Toppings, ToppingOrder, Lessons, Upgrades, talk lines
--   Recipes = {...}, Order = {...},
--   Kitchen = Stations module, Pantry = Pantry module,
--   Models = { [modelKey] = true } or nil (server passes its dish model builders)
-- })
local Validate = {}

local function isNum(v)
	return type(v) == "number" and v == v
end

function Validate.Run(ctx)
	local errors = {}
	local function err(fmt, ...)
		table.insert(errors, fmt:format(...))
	end
	local C, K = ctx.Config, ctx.Kitchen

	local upgradeIds = {}
	for _, u in ipairs(C.Upgrades or {}) do
		upgradeIds[u.Id] = true
	end
	local lessonsById = {}
	for i, l in ipairs(C.Lessons or {}) do
		if type(l.Id) ~= "string" or l.Id == "" then
			err("Lesson #%d has no Id", i)
		elseif lessonsById[l.Id] then
			err("Lesson id '%s' is used twice", l.Id)
		else
			lessonsById[l.Id] = l
		end
	end

	for pool, list in pairs(C.ToppingOrder or {}) do
		for _, k in ipairs(list) do
			if not C.Toppings[k] then
				err("ToppingOrder.%s: unknown topping '%s'", pool, k)
			end
		end
	end

	for id, r in pairs(ctx.Recipes) do
		local where = "Recipe " .. id
		if type(r.Name) ~= "string" or type(r.Icon) ~= "string" then
			err("%s: needs Name and Icon", where)
		end
		for _, f in ipairs({ "Coins", "XP", "MinSeconds" }) do
			if not isNum(r[f]) or r[f] < 0 then
				err("%s: %s must be a number >= 0", where, f)
			end
		end
		if type(r.Model) ~= "string" then
			err("%s: missing Model", where)
		elseif ctx.Models and not ctx.Models[r.Model] then
			err("%s: Model '%s' has no dish model builder", where, r.Model)
		end
		-- ingredients
		if type(r.Uses) ~= "table" then
			err("%s: missing Uses (pantry ingredients)", where)
		else
			for ing, n in pairs(r.Uses) do
				if not ctx.Pantry[ing] then
					err("%s: uses unknown ingredient '%s'", where, tostring(ing))
				end
				if not isNum(n) or n <= 0 or n % 1 ~= 0 then
					err("%s: ingredient '%s' amount must be a whole number > 0", where, tostring(ing))
				end
			end
		end
		-- unlock / teach
		if type(r.Unlock) ~= "table" or not isNum(r.Unlock.Level) or r.Unlock.Level < 1 then
			err("%s: Unlock.Level must be a number >= 1", where)
		end
		local teach = r.Teach
		if type(teach) ~= "table" or type(teach.Mentor) ~= "string" then
			err("%s: Teach.Mentor is missing", where)
		elseif teach.Lesson then
			local l = lessonsById[teach.Lesson]
			if not l then
				err("%s: Teach.Lesson '%s' doesn't exist", where, tostring(teach.Lesson))
			elseif l.Recipe ~= id then
				err("%s: lesson '%s' teaches %s, not this recipe", where, teach.Lesson, tostring(l.Recipe))
			end
		elseif teach.Talk then
			local lines = C[teach.Talk]
			if type(lines) ~= "table" or type(lines[1]) ~= "string" then
				err("%s: Teach.Talk '%s' isn't a list of dialogue lines in Config", where, tostring(teach.Talk))
			end
		else
			err("%s: Teach needs a Lesson or a Talk", where)
		end
		-- stages
		if type(r.Stages) ~= "table" or #r.Stages == 0 then
			err("%s: needs at least one stage", where)
		else
			local seen = {}
			for i, st in ipairs(r.Stages) do
				local sw = ("%s stage %d (%s)"):format(where, i, tostring(st.Id))
				if type(st.Id) ~= "string" then
					err("%s: missing Id", sw)
				elseif seen[st.Id] then
					err("%s: duplicate stage Id", sw)
				end
				seen[st.Id or i] = true
				if type(st.Label) ~= "string" then
					err("%s: missing Label", sw)
				end
				if not K.Kinds[st.Kind] then
					err("%s: unknown Kind '%s'", sw, tostring(st.Kind))
				end
				local station = K.Stations[st.Station]
				local method = K.Methods[st.Method]
				if not station then
					err("%s: unknown station '%s'", sw, tostring(st.Station))
				end
				if not method then
					err("%s: unknown method '%s'", sw, tostring(st.Method))
				elseif station and not station.Methods[st.Method] then
					err("%s: station %s doesn't support method %s", sw, st.Station, st.Method)
				end
				if st.Weight ~= nil and (not isNum(st.Weight) or st.Weight <= 0) then
					err("%s: Weight must be > 0", sw)
				end
				if st.AutoWith ~= nil and not upgradeIds[st.AutoWith] then
					err("%s: AutoWith '%s' isn't an upgrade", sw, tostring(st.AutoWith))
				end
				if st.Kind == "Skill" or st.Kind == "Order" then
					local mg = st.Minigame or (method and method.Minigame)
					local def = K.Minigames[mg or ""]
					if not def then
						err("%s: unsupported minigame '%s'", sw, tostring(mg))
					else
						if st.Kind == "Skill" and mg == "Pick" then
							err("%s: Skill stages need a scored minigame, not Pick", sw)
						end
						if st.Kind == "Order" and mg ~= "Pick" then
							err("%s: Order stages use the Pick minigame", sw)
						end
						for _, p in ipairs(def.Params) do
							if p == "Pool" then
								if not (C.ToppingOrder and C.ToppingOrder[st.Pool or ""]) then
									err("%s: Pool '%s' isn't in Config.ToppingOrder", sw, tostring(st.Pool))
								end
							elseif not isNum(st[p]) or st[p] <= 0 then
								err("%s: %s minigame needs %s > 0", sw, mg, p)
							end
						end
					end
				elseif st.Kind == "Background" then
					if not isNum(st.Seconds) or st.Seconds <= 0 then
						err("%s: Background stages need Seconds > 0", sw)
					end
					if not isNum(st.Window) or st.Window <= 0 then
						err("%s: Background stages need Window > 0", sw)
					end
				end
				if st.Kind == "Order" and r.Order and st.Pool ~= r.Order.Pool then
					err("%s: stage Pool '%s' differs from Order.Pool '%s'", sw, tostring(st.Pool), tostring(r.Order.Pool))
				end
			end
		end
		-- customer orders
		local o = r.Order
		if type(o) ~= "table" or type(o.Variants) ~= "table" then
			err("%s: needs Order.Variants", where)
		else
			if not o.Variants[o.Default or ""] then
				err("%s: Order.Default '%s' isn't a variant", where, tostring(o.Default))
			end
			local pool = {}
			for _, k in ipairs((C.ToppingOrder or {})[o.Pool or ""] or {}) do
				pool[k] = true
			end
			local function checkItem(vname, k)
				if not C.Toppings[k] then
					err("%s: variant %s uses unknown topping '%s'", where, vname, tostring(k))
				elseif not pool[k] then
					err("%s: variant %s item '%s' isn't in pool '%s'", where, vname, k, tostring(o.Pool))
				end
			end
			for vname, v in pairs(o.Variants) do
				local base = {}
				for _, k in ipairs(v.Base or {}) do
					checkItem(vname, k)
					base[k] = true
				end
				for _, group in ipairs(v.Choice or {}) do
					if type(group) ~= "table" or #group == 0 then
						err("%s: variant %s has an empty Choice group", where, vname)
					else
						for _, k in ipairs(group) do
							checkItem(vname, k)
						end
					end
				end
				for _, opt in ipairs(v.Optional or {}) do
					checkItem(vname, opt[1])
					if not isNum(opt[2]) or opt[2] < 0 or opt[2] > 1 then
						err("%s: variant %s optional '%s' needs a chance 0..1", where, vname, tostring(opt[1]))
					end
				end
				for _, k in ipairs(v.Removable or {}) do
					if not base[k] then
						err("%s: variant %s can only make Base items removable ('%s')", where, vname, tostring(k))
					end
				end
			end
		end
	end

	-- menu order
	local listed = {}
	for _, id in ipairs(ctx.Order) do
		if not ctx.Recipes[id] then
			err("RecipeOrder lists unknown recipe '%s'", tostring(id))
		elseif listed[id] then
			err("RecipeOrder lists '%s' twice", id)
		end
		listed[id] = true
	end
	for id in pairs(ctx.Recipes) do
		if not listed[id] then
			err("Recipe %s is missing from RecipeOrder", id)
		end
	end

	-- lessons point at real recipes and real toppings from that recipe's pool
	for _, l in ipairs(C.Lessons or {}) do
		local r = ctx.Recipes[l.Recipe or ""]
		if not r then
			err("Lesson %s: unknown recipe '%s'", tostring(l.Id), tostring(l.Recipe))
		else
			local pool = {}
			for _, k in ipairs((C.ToppingOrder or {})[r.Pool or ""] or {}) do
				pool[k] = true
			end
			for _, field in ipairs({ "Required", "RequireOneOf", "Forbidden" }) do
				for _, k in ipairs(l[field] or {}) do
					if not pool[k] then
						err("Lesson %s: %s '%s' isn't in the recipe's pool", tostring(l.Id), field, tostring(k))
					end
				end
			end
		end
	end

	table.sort(errors)
	return errors
end

return Validate
