-- Every creature card with its display id and the camera settings the add-on gives it (zoom, camera distance),
-- written to OUT/npc.json for tools/render/camfix.py.
return function(T, opts)
  local RG = T.RG
  local out = {}
  -- (the creatures a player's game has long since told the add-on about: dungeon bosses the table doesn't give a display for)
  local cre = T.L.models and T.L.models.creature
  if cre and RG.ARCADE_DUNGEON_CREATURE then
    RG.ARCADE_NPC = RG.ARCADE_NPC or {}
    for name, cid in pairs(RG.ARCADE_DUNGEON_CREATURE) do
      if cre[cid] and not RG.ARCADE_NPC[name] then RG.ARCADE_NPC[name] = cre[cid] end
    end
  end
  for _, c in ipairs(RG.ArcadeUI.CARDS) do
    local d = RG.ARCADE_NPC and RG.ARCADE_NPC[c.name]
    if d then
      out[#out + 1] = { name = c.name, disp = d, zoom = RG.ArcadeModelZoom(c), cam = RG.ArcadeCamScale(c), ref = c.ref, tier = c.tier }
    end
  end
  local fh = assert(io.open(opts.out .. "/npc.json", "wb"))
  fh:write(T.W.json(out))
  fh:close()
  io.stdout:write(#out .. " creature cards\n")
end
