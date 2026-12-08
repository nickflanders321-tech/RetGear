-- Item tooltip hitch hunting (only with TOOLTIPSIM=1; always passes). Every item tooltip runs seven of the add-on's post-calls;
-- here a geared level 60 Paladin hovers items from a bag full of gear (a bag add-on shows tooltips as the mouse crosses it),
-- cold (nothing remembered) and warm, and the instructions of each tooltip are counted.
if not os.getenv("TOOLTIPSIM") then return {} end
return {
  {
    name = "tooltipsim", about = "tooltip hitch hunting", race = "Human", class = "PALADIN", faction = "Alliance", level = 60,
    run = function(T)
      local W, RG, I, Inv, G = T.W, T.RG, T.I, T.Inv, T.G
      math.randomseed(5)
      local byLoc, all = {}, {}
      for id = 1000, 24000 do
        local it = I.get(id)
        if it and (it.classID == 2 or it.classID == 4) and it.loc ~= "" and it.quality >= 2 and it.req >= 30 and it.req <= 60 then
          byLoc[it.loc] = byLoc[it.loc] or {}; local l = byLoc[it.loc]; l[#l + 1] = id; all[#all + 1] = id
        end
      end
      for loc, list in pairs(byLoc) do
        if loc ~= "INVTYPE_BODY" and loc ~= "INVTYPE_TABARD" then local id = list[math.random(#list)]; T.give(id); T.equip(id) end
      end
      local bag = {}
      for i = 1, 60 do local id = all[math.random(#all)]; Inv.add(id, 1); bag[#bag + 1] = id end
      for f = 1, 300 do W.step(1 / 60, 60) end
      local counter
      local function count(fn)
        counter = 0; collectgarbage("stop"); local m0 = collectgarbage("count")
        debug.sethook(function() counter = counter + 1 end, "", 1000); fn(); debug.sethook()
        local g = collectgarbage("count") - m0; collectgarbage("restart"); collectgarbage("collect")
        return counter, g
      end
      local tt = G.GameTooltip
      local function show(id) tt:SetOwner(G.UIParent, "ANCHOR_NONE"); tt:SetItemByID(id) end
      local function run(label, ids)
        local worst, wi, total, garbage = 0, nil, 0, 0
        for _, id in ipairs(ids) do
          local c, g = count(function() show(id) end)
          total = total + c; garbage = garbage + g
          if c > worst then worst, wi = c, id end
        end
        print(string.format("TOOLTIP %-34s n=%3d  avg %6.1f k  worst %6.1f k (item %s)  garbage %.0f KB", label, #ids, total / #ids, worst, tostring(wi), garbage))
      end
      run("first hover, all cold", bag)
      run("same items again (warm)", bag)
      -- the same item's tooltip is set again several times a second while the mouse rests on it
      local rep = {}; for i = 1, 20 do rep[i] = bag[1] end
      run("one item refreshed 20 times", rep)
      -- a minute later: what is remembered per minute is made again
      for f = 1, 60 * 61 do W.step(1 / 60, 60) end
      run("a minute later, bag again", bag)
      -- a burst of item info arriving just before
      for i = 1, 100 do pcall(W.fire, "GET_ITEM_INFO_RECEIVED", all[i], true) end
      run("after a burst of item info", bag)
    end,
  },
}
