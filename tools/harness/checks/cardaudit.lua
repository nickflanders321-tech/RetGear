-- Every card a pack can hand out, looked at one by one: its data (name, text, rarity, picture), the picture it shows (a model,
-- a painting, a drawn scene, an item icon) and the card widget painted in every print without an error. Not a pass/fail
-- check of one rule: it writes the list of problems to CARDAUDIT_OUT (default /tmp/cardaudit.txt) and fails if there are any.
--   CARDAUDIT=1 lua5.1 tools/harness/run.lua --check-one tools/harness/checks/cardaudit.lua --name cardaudit --phase run --play
-- (--play: the item database, so an item's icon can be told from the game's question mark)
local OUT = os.getenv("CARDAUDIT_OUT") or "/tmp/cardaudit.txt"
return {
  {
    name = "cardaudit",
    about = "every card a pack can hold: complete data, a picture, paints in every print without an error (CARDAUDIT=1)",
    race = "Human", class = "PALADIN", faction = "Alliance", level = 60,
    skip = function() return not os.getenv("CARDAUDIT") end,
    run = function(T)
      local RG = T.RG
      local UI = RG.ArcadeUI
      local a = UI.store()
      a.coins = 1e9
      -- a pack of every kind makes the add-on build its pools
      pcall(RG.ArcadeOpenPack, "normal")
      local cards = UI.CARDS
      for n = 1, #(RG.ARCADE_SECRETS or {}) do RG.ArcadeSecretShow(RG.ArcadeSecretCard(n)) end   -- (the secret rares too: any pack can hold one)
      local pullable, why = {}, {}
      local function add(c, w) if c and not pullable[c] and not (RG.ARCADE_HELD and RG.ARCADE_HELD[c.name] and not c.mythic) then pullable[c] = true; why[c] = w end end
      for _, c in ipairs(cards) do
        if RG.ArcadeInAnyPack(c) and not c.rival and not (c.mythic and c.mythic.mount) then add(c, "any pack") end
      end
      for dn, p in pairs(RG.ArcadeDunPools or {}) do for _, c in ipairs(p.list) do add(c, "pack: " .. dn) end end
      for _, nm in ipairs(RG.ARCADE_MOUNT_ORDER or {}) do add(UI.byKey[nm], "mythic mount") end
      for dn, nm in pairs(RG.ARCADE_SET_MYTHIC or {}) do add(UI.byKey[nm], "set mythic: " .. dn) end
      for _, c in ipairs(cards) do if RG.ArcadeFoundOnly and RG.ArcadeFoundOnly(c) then add(c, "any pack, rarely") end end
      local list = {}
      for c in pairs(pullable) do list[#list + 1] = c end
      table.sort(list, function(x, y) return x.id < y.id end)

      local problems, byKind, byArt, scenes = {}, {}, {}, {}
      local function bad(c, what) problems[#problems + 1] = string.format("[%d] %s (kind %s, tier %s, %s): %s", c.id, tostring(c.name), tostring(c.kind), tostring(c.tier), why[c] or "?", what) end
      local seenName = {}
      local errs = {}
      local parent = T.G.CreateFrame("Frame", nil, T.G.UIParent)
      parent:SetSize(400, 600); parent:Show()
      local w = UI.makeCard(parent, 200)
      for _, c in ipairs(list) do
        byKind[c.kind] = (byKind[c.kind] or 0) + 1
        local nm = c.name
        if type(nm) ~= "string" or nm:match("^%s*$") then bad(c, "no name") end
        if type(nm) == "string" and (nm:find("nil", 1, true) == 1 or nm:find("%%s") or nm:find("^Item %d+$") or nm:find("^%?")) then bad(c, "name looks like a placeholder") end
        local key = c.key or c.name
        if seenName[key] then bad(c, "same key as card " .. seenName[key]) end
        seenName[key] = c.id
        if not UI.TIER[c.tier] then bad(c, "no such rarity") end
        if c.kind ~= 1 and c.kind ~= 2 and c.kind ~= 3 and c.kind ~= 4 then bad(c, "no such kind") end
        local tx = c.text
        if type(tx) ~= "string" or tx:match("^%s*$") then bad(c, "no text line")
        elseif tx:find("nil", 1, true) or tx:find("%%[sd]") or tx:find("{") then bad(c, "text looks unfinished: " .. tx) end
        -- the picture
        local kind, p1 = RG.ArcadePortrait(c)
        byArt[kind] = (byArt[kind] or 0) + 1
        if kind == "scene" then
          local cid = RG.ARCADE_DUNGEON_CREATURE and RG.ARCADE_DUNGEON_CREATURE[c.name]
          if c.kind == 2 and not cid and not c.mythic then bad(c, "a creature with no model: add it to RG.ARCADE_HELD or give it one") end
          scenes[#scenes + 1] = c.kind .. "/" .. c.tier .. "/" .. c.name .. "/" .. tostring(c.text) .. (cid and ("/MODEL-LATER " .. cid) or (c.mythic and "/mythic art" or ""))
        end
        if kind == "icon" then
          if not p1 or p1 == "" then bad(c, "no icon")
          elseif not c.mythic and (tostring(p1):find("QuestionMark", 1, true) or p1 == 134400) then bad(c, "icon is the question mark (item " .. tostring(c.ref) .. ")") end
        elseif kind == "model" then
          if not p1 or p1 <= 0 then bad(c, "model with no display id") end
        end
        if c.mythic and not (c.mythic.art or c.mythic.icon or c.mythic.file or c.mythic.tex or kind) then bad(c, "Mythic with no art") end
        -- paint in every print
        for f = 1, 5 do
          local ok, e = pcall(UI.paint, w, c, f, 1)
          if not ok then errs[#errs + 1] = c.name .. " print " .. f .. ": " .. tostring(e); bad(c, "paint error in print " .. f .. ": " .. tostring(e):sub(1, 120)); break end
        end
        local ok2, nameShown = pcall(function() local n = rawget(w, "roadOn") and w.roadName or w.name; return n and n.GetText and n:GetText() end)
        if ok2 and not c.mythic and (nameShown == nil or nameShown == "") then bad(c, "the card paints with no name on it") end
      end
      -- and real packs: thousands of them, of every size and for every dungeon, raid and holiday, each pull a card the
      -- audit above looked at, in a print that exists, with its numbers
      local opened, pulled, strays = 0, {}, {}
      local function pack(kind, dn)
        local ok, got = pcall(RG.ArcadeOpenPack, kind, dn)
        if not ok then problems[#problems + 1] = "opening a " .. kind .. " pack " .. tostring(dn) .. " raised: " .. tostring(got):sub(1, 150) return end
        if not got then return end
        opened = opened + 1
        for _, g in ipairs(got) do
          local c = g.card
          if type(c) ~= "table" or not pullable[c] then strays[#strays + 1] = tostring(c and c.name) .. " (" .. kind .. " " .. tostring(dn) .. ")"
          else
            pulled[c] = (pulled[c] or 0) + 1
            if type(g.finish) ~= "number" or g.finish < 1 or g.finish > 5 then bad(c, "pulled in print " .. tostring(g.finish)) end
            if type(g.value) ~= "number" or g.value ~= g.value then bad(c, "pulled with no value") end
          end
        end
      end
      for i = 1, 4000 do pack("normal") end
      for i = 1, 1000 do pack("jumbo") end
      for i = 1, 400 do pack("super") end
      a.dunClear = a.dunClear or {}
      for dn, p in pairs(RG.ArcadeDunPools or {}) do
        a.dunClear[dn] = true
        for i = 1, 60 do pack("dungeon", dn) end
      end
      local never = 0
      for _, c in ipairs(list) do if not pulled[c] then never = never + 1 end end
      for i = 1, math.min(#strays, 20) do problems[#problems + 1] = "a pack gave a card the audit did not list: " .. strays[i] end
      -- one model for many different creatures is the game's stand-in look, not their own (nine Barrow Deeps bosses were one orc,
      -- the Wild King and Kathris one spider). Custom looks (id 100000 and up) shared by three or more names are listed as problems;
      -- every other shared model is written to the report to look at
      local share = {}
      for _, c in ipairs(list) do
        if c.kind == 2 and not c.mythic then
          local d = RG.ARCADE_NPC and RG.ARCADE_NPC[c.name]
          if d then
            local nm = c.name:gsub("^Witness: ", "")
            share[d] = share[d] or {}
            local dup = false
            for _, x in ipairs(share[d]) do if x == nm then dup = true end end
            if not dup then share[d][#share[d] + 1] = nm end
          end
        end
      end
      local shared = {}
      for d, t in pairs(share) do
        if #t >= 2 then shared[#shared + 1] = d .. ": " .. table.concat(t, " | ") end
        if d >= 100000 and #t >= 3 then problems[#problems + 1] = "model " .. d .. " is shared by " .. #t .. " creatures (a stand-in?): " .. table.concat(t, ", ") end
      end
      table.sort(shared)
      local out = io.open(OUT, "w")
      out:write(string.format("opened %d packs; %d of the %d cards came out (the rest are Mythics and rare picks)\n", opened, #list - never, #list))
      out:write(string.format("%d cards a pack can hold (of %d); kinds: ", #list, #cards))
      for k, n in pairs(byKind) do out:write(k, "=", n, " ") end
      out:write("\npictures: ")
      for k, n in pairs(byArt) do out:write(k, "=", n, " ") end
      out:write(string.format("\n%d problems\n", #problems))
      for _, p in ipairs(problems) do out:write(p, "\n") end
      for _, s in ipairs(scenes) do out:write("SCENE ", s, "\n") end
      for _, s in ipairs(shared) do out:write("SHARED ", s, "\n") end
      out:close()
      T.eq(#problems, 0, #problems .. " card problems, listed in " .. OUT)
    end,
  },
}
