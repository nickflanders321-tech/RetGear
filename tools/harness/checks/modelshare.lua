-- Which creature cards share one model (a stand-in the game gave, or a wrong id): MODELSHARE=1, writes MODELSHARE_OUT
local OUT = os.getenv("MODELSHARE_OUT") or "/tmp/modelshare.txt"
return { {
  name = "modelshare", about = "creature cards that share a model", race = "Human", class = "PALADIN", faction = "Alliance", level = 60,
  skip = function() return not os.getenv("MODELSHARE") end,
  run = function(T)
    local RG = T.RG
    local by = {}
    for _, c in ipairs(RG.ArcadeUI.CARDS) do
      if c.kind == 2 then
        local d = RG.ARCADE_NPC and RG.ARCADE_NPC[c.name]
        if d then by[d] = by[d] or {}; local t = by[d]; local seen = false; for _, x in ipairs(t) do if x == c.name then seen = true end end; if not seen then t[#t + 1] = c.name end end
      end
    end
    local f = io.open(OUT, "w")
    local keys = {}
    for d, t in pairs(by) do if #t > 1 then keys[#keys + 1] = d end end
    table.sort(keys, function(a, b) return #by[a] > #by[b] end)
    for _, d in ipairs(keys) do f:write(d, "\t", #by[d], "\t", table.concat(by[d], " | "), "\n") end
    f:close()
    T.ok(true, #keys .. " shared models")
  end } }
