-- longest.lua: Lua 5.5, run by the interpreter compiled into liblongest_lua.so.

-- [snippet:lua]
-- Returns start * 1000 + steps for the longest chain that starts below limit.
function longest(limit)
  local best, most = 0, 0
  for start = 1, limit - 1 do
    local n, steps = start, 0
    while n ~= 1 do
      if n % 2 == 0 then n = n // 2 else n = 3 * n + 1 end
      steps = steps + 1
    end
    if steps > most then best, most = start, steps end
  end
  return best * 1000 + most
end
-- [/snippet]
