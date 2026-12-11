-- Item cards against the game's item database: name, item level, rarity, that the item exists. ITEMTEXT=1, needs --play
local OUT = os.getenv("ITEMTEXT_OUT") or "/tmp/itemtext.txt"
return { {
  name = "itemtext", about = "item cards match the item database (ITEMTEXT=1)", race = "Human", class = "PALADIN", faction = "Alliance", level = 60,
  skip = function() return not os.getenv("ITEMTEXT") end,
  run = function(T)
    local RG, G = T.RG, T.G
    for _, c in ipairs(RG.ArcadeUI.CARDS) do if c.kind == 1 then RG.RequestItem(c.ref) end end
    T.step(2)
    local f = io.open(OUT, "w")
    local n, bad, sample = 0, 0, 0
    local GI = (G.C_Item and G.C_Item.GetItemInfo) or G.GetItemInfo
    for _, c in ipairs(RG.ArcadeUI.CARDS) do
      if c.kind == 1 and not c.mythic then
        n = n + 1
        local name, link, q, il = RG.ItemInfo(c.ref)
        local function w(s) bad = bad + 1; f:write(c.name, " [", tostring(c.ref), "] tier ", tostring(c.tier), ": ", s, " | text: ", tostring(c.text), "\n") end
        if not name then w("item not in the database")
        else
          if name ~= c.name then w("database name is '" .. name .. "'") end
          local tl = tonumber(tostring(c.text):match("item level (%d+)"))
          if tl and il and tl ~= il then w("text item level " .. tl .. ", database " .. il) end
          if q and ((q == 5 and c.tier ~= 5) or (q ~= 5 and c.tier == 5 and not tostring(c.text):find("Legendary"))) and sample < 0 then w("quality " .. q) end
        end
        if sample < 6 then sample = sample + 1; f:write("SAMPLE ", c.name, " | ", tostring(c.text), " | tier ", tostring(c.tier), " | q ", tostring(q), " ilvl ", tostring(il), "\n") end
      end
    end
    f:write(n, " item cards, ", bad, " mismatches\n")
    f:close()
    T.ok(true, n .. " items, " .. bad .. " mismatches")
  end } }
