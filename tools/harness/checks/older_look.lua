-- The older bosses, Legendaries and places in the road cards' look (v1.114, ArcadeRoad.lua, ArcadeLookCards.lua)
return {
  {
    name = "older-look",
    about = "every older boss, Legendary creature and place is painted in the road cards' look with its crown and rails, a boss with a Full art scene keeps it, and a widget that showed one shows an ordinary card clean again",
    race = "Dwarf", class = "PALADIN", level = 60,
    run = function(T)
      local RG = T.RG
      local U = RG.ArcadeUI
      local a = U.store()
      local big, mid, small = U.makeCard(T.G.UIParent, 230), U.makeCard(T.G.UIParent, 100), U.makeCard(T.G.UIParent, 74)
      local n, bad, scenes, bosses, places = 0, {}, 0, 0, 0
      -- (two stand-ins of the game's own have no picture to paint: they keep the ordinary card)
      local PLAIN = { ["Well of Sorrow"] = true, ["Deathless Marrow"] = true }
      local function no(c, what) bad[#bad + 1] = c.name .. ": " .. what end
      for _, c in ipairs(U.CARDS) do
        if not c.road and c.tier ~= 7 and not c.mythic then
          local text = c.text or ""
          local boss = c.kind == 2 and (text:find("^Boss,") or text:find("^%a+ boss") or c.tier == 5)
          local look = RG.ArcadeLookOf(c, 1)
          if (boss or c.kind == 3) and not look and not PLAIN[c.name] then no(c, "no picture of its own") end
          if look then
            n = n + 1
            if c.kind == 2 then bosses = bosses + 1 elseif c.kind == 3 then places = places + 1 else no(c, "neither a creature nor a place") end
            if (look.line or "") == "" then no(c, "no line under its name") end
            if look.bg and not RG.RoadCell(look.bg) then no(c, "no home behind it") end
            if look.fig then
              if not RG.RoadCell(look.fig) then no(c, "no figure") end
              local _, l, r, t, b = RG.RoadCell(look.fig)
              if not (l >= 0 and r <= 1 and t >= 0 and b <= 1 and r > l and b > t) then no(c, "its figure lies off its sheet") end
              if look.fig[7] > 400 then no(c, "its figure starts too low") end
            end
            for f = 1, 5 do
              local scene = RG.ArcadeFullScene(c, f)
              for _, w in ipairs({ big, mid, small }) do local ok, e = pcall(U.paint, w, c, f, 1); if not ok then no(c, "print " .. f .. ": " .. tostring(e)) end end
              if scene then scenes = scenes + 1; if big.roadOn or not big.sceneArt.on then no(c, "its Full art scene is gone") end
              elseif not big.roadOn or not big.roadBg:IsShown() then no(c, "print " .. f .. " isn't painted") end
              if not scene then
                if big.roadName:GetText() ~= c.name then no(c, "its name reads " .. tostring(big.roadName:GetText())) end
                local d = rawget(big, "bord")
                if c.tier >= 4 and not (d.crownL:IsShown() and d.dot:IsShown()) then no(c, "print " .. f .. " has no crown") end
                if f ~= 4 and RG.ArcadeRailOf(c) and not d.railL:IsShown() then no(c, "print " .. f .. " has no rails") end
                if d.crownL:GetParent() ~= big.roadM then no(c, "its crown stands before its face") end
              end
            end
          end
        end
      end
      T.eq(table.concat(bad, "; "), "", "every older boss and place is whole")
      T.ok(bosses >= 400 and places >= 400, "bosses " .. bosses .. ", places " .. places)
      T.ok(scenes >= 50, "Full art scenes kept: " .. scenes)
      -- an ordinary card after one of them: its own frame, its crown on top again
      local plain; for _, c in ipairs(U.CARDS) do if c.kind == 2 and c.tier == 4 and not c.road and not c.mythic and not RG.ArcadeLookOf(c, 1) then plain = c break end end
      U.paint(big, U.byKey["Herod"], 1, 1); U.paint(big, plain, 1, 1)
      for _, k in ipairs({ "roadC", "roadM", "roadO", "roadName", "roadText", "roadStory", "roadLine", "roadCap" }) do T.eq(big[k]:IsShown() and true or false, false, k .. " is away on an ordinary card") end
      T.eq(big.name:GetText(), plain.name, "and the ordinary card has its name")
      T.eq(big.bord.crownL:GetParent(), big.top, "and its crown is on top"); T.eq(big.bord.dot:IsShown() and true or false, false, "and its emblem is its own")
      -- a common creature, an item: as they were
      T.eq(RG.ArcadeLookOf(plain, 1), nil, plain.name .. " keeps the ordinary frame")
      for _, c in ipairs(U.CARDS) do if c.kind == 1 and not c.road and not c.mythic and RG.ArcadeLookOf(c, 1) then T.eq(c.name, nil, "an item in the new look") break end end
      -- a Field Guide stamp stands over the name, inside the card
      local field; for _, c in ipairs(U.CARDS) do if c.field and RG.ArcadeLookOf(c, 1) then field = c break end end
      T.ok(field, "a Field Guide card in the look")
      -- the picture leans toward the mouse and settles again
      U.paint(big, U.byKey["Herod"], 1, 1); big:Show()
      local before = select(4, big.roadFig:GetPoint(1))
      RG.RoadPlace(big, 5, 0, 1); T.ok(select(4, big.roadFig:GetPoint(1)) ~= before, "the figure moves")
      RG.RoadPlace(big, 0, 0, 0); T.eq(select(4, big.roadFig:GetPoint(1)), before, "and comes back")
      -- the Arena: in the hand it tells its rules
      T.ok(RG.ArcadeLookOf(U.byKey["Herod"], 1), "Herod is painted"); T.eq(a.coins ~= nil, true, "the store is whole")
    end,
  },
}
