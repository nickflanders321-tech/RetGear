-- Card borders: every dungeon and raid has its rails, every rarity its crest, a Mythic's boss steps out of its window, and a card widget used again shows nothing of the card before.
return {
  {
    name = "card-borders",
    about = "side rails by place, crests by rarity, the Mythic's boss out of its frame, and reused widgets put back as they were",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local RG, G = T.RG, T.G
      local U = RG.ArcadeUI
      -- the places and the rarities
      local bare = {}
      for _, d in ipairs(RG.ARCADE_DUNGEONS) do
        if not d.holiday then
          local kit = RG.ArcadeRailOf({ name = "", key = "", dun = d[1] })
          if not (kit and RG.ARCADE_RAILS[kit]) then bare[#bare + 1] = d[1] end
        end
      end
      T.eq(table.concat(bare, ", "), "", "every dungeon and raid has side rails")
      for t = 1, 7 do T.eq(RG.ArcadeCrestOf({ tier = t }), t, "rarity " .. t .. " has a crest") end

      local host = G.CreateFrame("Frame", nil, G.UIParent); host:SetAllPoints(G.UIParent); host:Show()
      local ws = {}
      for i, size in ipairs({ 230, 136, 104 }) do ws[i] = U.makeCard(host, size); ws[i]:SetPoint("CENTER") end
      local w = ws[1]
      -- what a card shows: its pieces, where the frame's parts are, the creature's place and the emblem
      local function look(c)
        local o, d, m = {}, c.bord, rawget(c, "model")
        for k, t in ipairs(d and d.all or {}) do
          local shown = t:IsShown()
          o[#o + 1] = k .. (shown and table.concat({ "on", string.format("%.1f %.1f", t:GetLeft() - c:GetLeft(), t:GetTop() - c:GetTop()), t:GetParent() == c.top and "top" or "back" }, " ") or "off")
        end
        for _, k in ipairs({ "win", "frameTex", "edge" }) do o[#o + 1] = k .. (c[k]:GetParent() == c.top and " top" or " back") end
        o[#o + 1] = string.format("emblem %.1f %.1f", c.crest:GetWidth(), c.crest:GetTop() - c:GetTop())
        if m and m:IsShown() then o[#o + 1] = string.format("model %.1f %.1f %.3f +%d", m:GetWidth(), m:GetHeight(), m.cam or 0, m:GetFrameLevel() - c:GetFrameLevel()) end
        o[#o + 1] = "text +" .. (c.top:GetFrameLevel() - c:GetFrameLevel())
        return table.concat(o, " | ")
      end
      local myth, plain = U.byKey["Mythic: The Deadmines"], U.byKey["Defias Pirate"]
      local function paint(c, f) U.paint(w, c, f, 1); return look(w) end
      local plain0 = paint(plain, 1)
      T.ok(not plain0:find("back"), "a common card's frame is where it belongs")
      for _, f in ipairs({ 4, 1 }) do
        local m1 = paint(myth, f)
        T.ok(rawget(w, "brk") and w.brk.on, "a big Mythic's boss is out of its window (print " .. f .. ")")
        T.ok(w.model:GetFrameLevel() > w.win:GetParent():GetFrameLevel() and w.model:GetFrameLevel() < w.top:GetFrameLevel(), "in front of the frame, behind the numbers and the name")
        T.ok(w.model:GetTop() > w:GetTop() + 10, "its head can stand above the card")
        T.eq(paint(plain, 1), plain0, "an ordinary card after it is as before")
        T.eq(paint(myth, f), m1, "and the Mythic again is the same Mythic")
      end
      paint(myth, 4); U.paint(w, myth, nil)
      local left = 0
      for _, t in ipairs(w.bord.all) do if t:IsShown() then left = left + 1 end end
      T.eq(left, 0, "an empty slot has no border")
      T.ok(not w.brk.on, "and no boss")
      -- a boss kept hidden for a while (the Mythic moment) is not taken for one the game can't draw; one that is, is
      local file = w.model.GetModelFileID
      paint(myth, 4)
      local m = w.model
      m:Hide(); T.step(5); T.ok(w.brk.on and not w.brk.pic, "a hidden boss is waited for")
      m:Show(); T.step(5); T.ok(m:IsShown() and not w.brk.pic, "and stays the model once shown")
      if RG.BossCell and RG.BossCell("The Deadmines") then
        rawset(m, "GetModelFileID", function() return 0 end)
        paint(myth, 4); T.step(6)
        T.ok(w.brk.pic and w.brk.tex:IsShown() and not m:IsShown(), "a boss the game can't draw shows its picture")
        rawset(m, "GetModelFileID", nil)
        T.eq(paint(plain, 1), plain0, "and is gone from the next card")
      end
      -- every card at three sizes (the hook itself, so an error isn't swallowed)
      local errs, over = {}, {}
      for _, c in ipairs(U.CARDS) do
        local f = c.tier == 7 and 4 or ((c.id or 0) % 5) + 1
        for _, cw in ipairs(ws) do
          U.paint(cw, c, f, 1)
          local ok, e = pcall(function() RG.ArcadeBorder(cw, nil); RG.ArcadeBorder(cw, c, f) end)
          if not ok and #errs < 5 then errs[#errs + 1] = c.name .. ": " .. tostring(e) end
          if cw.cw < 190 then     -- (a small card's border stays by the card: the grid's cards are 6 apart, the pack's 10)
            for _, t in ipairs((rawget(cw, "bord") or {}).all or {}) do
              if t:IsShown() and t ~= cw.bord.crownL and t ~= cw.bord.crownR and cw:GetLeft() - t:GetLeft() > 0.036 * cw.cw and #over < 5 then over[#over + 1] = c.name end
            end
          end
        end
      end
      T.eq(table.concat(errs, "; "), "", "no errors on any card at three sizes")
      T.eq(table.concat(over, "; "), "", "small cards' borders don't reach their neighbours")
      host:Hide()
    end,
  },
}
