-- Reads simulated duels and corrects the price of each effect the item and place rules are made of -> itemprices.lua.
--     lua5.1 tools/balance/fititems.lua STRENGTH CSV...     (then run itemrules.lua again)
local dir = arg[0]:match("^(.*)/tools/balance/") or "."
local L = dofile(dir .. "/tools/balance/lib.lua")
local files, k = {}, tonumber(arg[1]); for i = 2, #arg do files[#files + 1] = arg[i] end
local st = L.read(files)
local P = {}; do local f = io.open(dir .. "/tools/balance/itemprices.lua"); if f then f:close(); P = dofile(dir .. "/tools/balance/itemprices.lua") end end
local rows = {}
for l in io.lines(dir .. "/tools/harness/.cache/itemrules.tsv") do
  local key, kind, p, r, cost, stat = l:match("^(.-)\t(.-)\t(.-)\t(.-)\t(.-)\t(.-)\t"); local t = st[key]
  if p ~= "hand" and t and t.dn > 60 then rows[#rows + 1] = { all = p == "weapon" and "weapon" or "spell", a = p == "weapon" and "stat" .. stat or p, b = r ~= "none" and r or nil, y = (t.dw / t.dn - .5) * 100, n = t.dn } end
end
-- how strong each part makes its card, all at once (each pulled toward nothing the less it was seen)
local w = {}
for _ = 1, 60 do
  for _, part in ipairs({ "all", "a", "b" }) do
    local s, n = {}, {}
    for _, r in ipairs(rows) do local id = r[part]; if id then local rest = 0; for _, q in ipairs({ "all", "a", "b" }) do if q ~= part and r[q] then rest = rest + (w[r[q]] or 0) end end s[id] = (s[id] or 0) + (r.y - rest) * r.n; n[id] = (n[id] or 0) + r.n end end
    for id, v in pairs(s) do w[id] = v / (n[id] + (part == "all" and 0 or 2500)) end
  end
end
local l, err = {}, 0
for _, r in ipairs(rows) do err = err + r.y * r.y end
for id, v in pairs(w) do P[id] = math.max(-1.6, math.min(2.5, (P[id] or 0) + v * k)); l[#l + 1] = { id, v } end
table.sort(l, function(a, b) return math.abs(a[2]) > math.abs(b[2]) end)
for i = 1, 24 do if l[i] then io.write(string.format("%s %+.1f%%  ", l[i][1], l[i][2])) end end
print(string.format("\n%d cards, typical distance from even %.2f%%", #rows, math.sqrt(err / #rows)))
local ids = {}; for id in pairs(P) do ids[#ids + 1] = id end; table.sort(ids)
local f = io.open(dir .. "/tools/balance/itemprices.lua", "w"); f:write("-- What simulated duels added to each effect's price, in mana (written by fititems.lua)\nreturn {\n")
for _, id in ipairs(ids) do f:write(string.format("  [%q] = %.2f,\n", id, P[id])) end f:write("}\n"); f:close()
