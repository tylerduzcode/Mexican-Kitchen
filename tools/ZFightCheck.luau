-- Z-fighting detector. Finds pairs of visible parts whose faces lie in the same
-- plane, face the same way and overlap where you can actually see them: those
-- flicker in game. Paste it into the command bar (Edit, for the world) or run it in
-- a running server (to include the runtime decor and pets). It returns
-- (count, report); fix what it lists and run it again until the count is 0.
--
-- What counts
--   * Block parts' six faces and Cylinder end caps (as their inscribed square).
--     Balls, wedges and mesh parts are skipped.
--   * Both parts visible (Transparency < 0.98). Players' characters and the
--     engine's R15 body parts of NPCs are skipped (Roblox's own rig).
--   * Faces facing opposite ways (two parts touching) never flicker: ignored.
--   * Hidden overlaps are ignored: if every sample point of the shared area has an
--     opaque solid block right in front of it (e.g. both faces are underground or
--     buried in a wall), nobody can see it flicker.
local Players = game:GetService("Players")

local EPS = 0.004 -- studs between planes that still flicker
local MIN_OVERLAP = 0.02 -- smallest overlap (studs) on both axes that counts
local GRID = 5 -- sample points per side when testing whether an overlap is hidden

local R15 = {}
for _, n in ipairs({
	"Head", "UpperTorso", "LowerTorso", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm",
	"RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot", "HumanoidRootPart",
}) do
	R15[n] = true
end

local function counted(p)
	if p.Transparency >= 0.98 then
		return false
	end
	local m = p:FindFirstAncestorOfClass("Model")
	if m and R15[p.Name] and m:FindFirstChildOfClass("Humanoid") then
		return false
	end
	while m do
		if Players:GetPlayerFromCharacter(m) then
			return false
		end
		m = m:FindFirstAncestorOfClass("Model")
	end
	return true
end

-- Faces of a part: { n = normal, c = center, u, v = in-plane axes, hu, hv = half sizes }
local function faces(p)
	local out = {}
	if not p:IsA("Part") or p:FindFirstChildOfClass("SpecialMesh") then
		return out
	end
	local cf, s = p.CFrame, p.Size
	local axes = { cf.RightVector, cf.UpVector, -cf.LookVector }
	local half = { s.X / 2, s.Y / 2, s.Z / 2 }
	if p.Shape == Enum.PartType.Block then
		for i = 1, 3 do
			local j, k = i % 3 + 1, (i + 1) % 3 + 1
			for _, sgn in ipairs({ 1, -1 }) do
				table.insert(out, { n = axes[i] * sgn, c = cf.Position + axes[i] * sgn * half[i], u = axes[j], v = axes[k], hu = half[j], hv = half[k] })
			end
		end
	elseif p.Shape == Enum.PartType.Cylinder then
		local r = math.min(s.Y, s.Z) / 2 * 0.7071
		for _, sgn in ipairs({ 1, -1 }) do
			table.insert(out, { n = axes[1] * sgn, c = cf.Position + axes[1] * sgn * half[1], u = axes[2], v = axes[3], hu = r, hv = r })
		end
	end
	return out
end

local function overlaps(a, b)
	local d = b.c - a.c
	for _, ax in ipairs({ a.u, a.v, b.u, b.v }) do
		local ra = a.hu * math.abs(a.u:Dot(ax)) + a.hv * math.abs(a.v:Dot(ax))
		local rb = b.hu * math.abs(b.u:Dot(ax)) + b.hv * math.abs(b.v:Dot(ax))
		if ra + rb - math.abs(d:Dot(ax)) < MIN_OVERLAP then
			return false
		end
	end
	return true
end

local function inRect(f, pt, margin)
	local d = pt - f.c
	return math.abs(d:Dot(f.u)) <= f.hu + margin and math.abs(d:Dot(f.v)) <= f.hv + margin
end

-- Is this point inside an opaque solid Block part (other than the pair)?
local params = OverlapParams.new()
local function buried(pt, a, b)
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { a, b }
	for _, q in ipairs(workspace:GetPartBoundsInBox(CFrame.new(pt), Vector3.new(0.01, 0.01, 0.01), params)) do
		if q:IsA("Part") and q.Shape == Enum.PartType.Block and q.Transparency < 0.2 and not q:FindFirstChildOfClass("SpecialMesh") then
			local lp = q.CFrame:PointToObjectSpace(pt)
			local h = q.Size / 2
			if math.abs(lp.X) < h.X and math.abs(lp.Y) < h.Y and math.abs(lp.Z) < h.Z then
				return true
			end
		end
	end
	return false
end

-- Visible if any sample of the shared area has nothing solid right in front of it.
local function visibleOverlap(f, g)
	for i = 0, GRID - 1 do
		for j = 0, GRID - 1 do
			local su = (i + 0.5) / GRID * 2 - 1
			local sv = (j + 0.5) / GRID * 2 - 1
			local pt = f.c + f.u * (su * f.hu) + f.v * (sv * f.hv)
			if inRect(g, pt, -0.01) and not buried(pt + f.n * 0.03, f.part, g.part) then
				return true
			end
		end
	end
	return false
end

local function dirKey(n)
	return ("%d,%d,%d"):format(math.round(n.X * 50), math.round(n.Y * 50), math.round(n.Z * 50))
end

local function run(root)
	root = root or workspace
	local buckets, all, ids, nextId = {}, {}, {}, 0
	for _, p in ipairs(root:GetDescendants()) do
		if p:IsA("BasePart") and counted(p) then
			nextId += 1
			ids[p] = nextId -- a number per part (GetDebugId needs plugin access)
			for _, f in ipairs(faces(p)) do
				f.part = p
				f.d = f.n:Dot(f.c)
				table.insert(all, f)
				local k = dirKey(f.n) .. "|" .. math.round(f.d / 0.01)
				buckets[k] = buckets[k] or {}
				table.insert(buckets[k], f)
			end
		end
	end
	local count, seen, checked, lines = 0, {}, {}, {}
	for i, f in ipairs(all) do
		if i % 2000 == 0 then
			task.wait() -- yield now and then: a game Script would hit the execution time limit
		end
		local base = math.round(f.d / 0.01)
		local dk = dirKey(f.n)
		for db = -1, 1 do
			for _, g in ipairs(buckets[dk .. "|" .. (base + db)] or {}) do
				if g.part ~= f.part and f.n:Dot(g.n) > 0.9995 and math.abs(f.d - g.d) < EPS then
					local ia, ib = ids[f.part], ids[g.part]
					local id = math.min(ia, ib) .. ":" .. math.max(ia, ib) -- one report per part pair
					local fa, fb = tostring(f), tostring(g)
					local fid = fa < fb and fa .. fb or fb .. fa -- each face pair checked once
					if not seen[id] and not checked[fid] then
						checked[fid] = true
						if overlaps(f, g) and (visibleOverlap(f, g) or visibleOverlap(g, f)) then
							seen[id] = true
							count += 1
							if #lines < 80 then
								table.insert(lines, f.part:GetFullName() .. "  <->  " .. g.part:GetFullName())
							end
						end
					end
				end
			end
		end
	end
	return count, ("%d z-fighting pair(s) (%d faces checked)\n%s"):format(count, #all, table.concat(lines, "\n"))
end

return run()
