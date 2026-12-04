-- Each file's cost at login (tools/perf/README.md): time and memory of each file as the TOC loads it, then of the
-- login events and the first seconds. Run from the repo root (tools/perf/run.sh does):
--   lua5.1 tools/perf/load.lua OUTFILE [run.lua's arguments, --login-only among them]
local out = table.remove(arg, 1)
arg[0] = "tools/harness/run.lua"
package.path = "tools/harness/?.lua;" .. package.path
local W = require("wow")
local rows = {}
local rawLoad = W.loadFile
W.loadFile = function(root, path, ...)
  collectgarbage("collect")
  local k0, t0 = collectgarbage("count"), os.clock()
  local r = rawLoad(root, path, ...)
  local dt = (os.clock() - t0) * 1000
  collectgarbage("collect")
  rows[#rows + 1] = { path, dt, collectgarbage("count") - k0 }
  return r
end
local ev = {}
local rawCall = W.call
local depth = 0
W.call = function(label, fn, ...)
  if W.phase ~= "login" then return rawCall(label, fn, ...) end
  depth = depth + 1
  local t0 = os.clock()
  local ok = rawCall(label, fn, ...)
  local dt = (os.clock() - t0) * 1000
  depth = depth - 1
  if depth == 0 then ev[label] = (ev[label] or 0) + dt end
  return ok
end
local rawExit = os.exit
os.exit = function(code)
  local fh = assert(io.open(out, "w"))
  local tms, tkb = 0, 0
  for _, r in ipairs(rows) do tms = tms + r[2]; tkb = tkb + r[3] end
  fh:write(string.format("load: %.0f ms, %.1f MB kept, %d files\n", tms, tkb / 1024, #rows))
  table.sort(rows, function(a, b) return a[3] > b[3] end)
  fh:write("-- by memory kept (KB), ms\n")
  for i = 1, math.min(45, #rows) do fh:write(string.format("%9.0f KB %8.1f ms  %s\n", rows[i][3], rows[i][2], rows[i][1])) end
  table.sort(rows, function(a, b) return a[2] > b[2] end)
  fh:write("-- by time\n")
  for i = 1, math.min(25, #rows) do fh:write(string.format("%9.0f KB %8.1f ms  %s\n", rows[i][3], rows[i][2], rows[i][1])) end
  local e = {}
  local tot = 0
  for k, v in pairs(ev) do e[#e + 1] = { k, v }; tot = tot + v end
  table.sort(e, function(a, b) return a[2] > b[2] end)
  fh:write(string.format("-- login events and the first seconds: %.0f ms\n", tot))
  for i = 1, math.min(40, #e) do fh:write(string.format("%8.1f ms  %s\n", e[i][2], e[i][1])) end
  collectgarbage("collect")
  fh:write(string.format("memory after login: %.1f MB (the whole Lua state: harness included)\n", collectgarbage("count") / 1024))
  fh:close()
  rawExit(code)
end
dofile("tools/harness/run.lua")
