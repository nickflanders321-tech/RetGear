return { { name = "dumpcards", about = "every card, with its derived rules, to CARDS_OUT (a .tsv)", race = "Human", class = "PALADIN", faction = "Alliance", level = 60,
  run = function(T)
    local RG = T.RG; local UI = RG.ArcadeUI; local a = UI.store(); a.coins = 1e9; pcall(RG.ArcadeOpenPack, "normal")
    local s = function(v) return (tostring(v == nil and "" or v):gsub("[\t\r\n]", " / ")) end
    local f = io.open(os.getenv("CARDS_OUT"), "w")
    f:write(table.concat({"id","name","kind","tier","ref","text","dun","rival","mythic","mount","art","artv","cost","atk","hp","dur","type","tribe","hclass","rules","lore","kw","held","year","keys","design"}, "\t"), "\n")
    for _, c in ipairs(UI.CARDS) do
      local k, p = RG.ArcadePortrait(c); local d = c.def or RG.Battle.derive(c); local kw, ks = {}, {}
      if type(d.kw) == "table" then for x, v in pairs(d.kw) do kw[#kw + 1] = type(x) == "number" and s(v) or x end end
      for x in pairs(c) do ks[#ks + 1] = s(x) end; table.sort(ks)
      f:write(table.concat({s(c.id),s(c.name),s(c.kind),s(c.tier),s(c.ref),s(c.text),s(c.dun),s(c.rival and 1),s(c.mythic and 1),s(c.mythic and c.mythic.mount and 1),s(k),s(p),s(d.cost),s(d.atk),s(d.hp),s(d.dur),s(d.type),s(d.tribe),s(d.hclass),s(d.text),s(d.lore),table.concat(kw, ","),s(RG.ARCADE_HELD and RG.ARCADE_HELD[c.name] and 1),s(c.year),table.concat(ks, ","),s(d.design)}, "\t"), "\n")
    end
    f:close(); T.ok = true
  end } }
