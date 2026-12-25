## longest.nim: Nim, which translates the program to C; the compiler of the NDK does the rest.

proc steps(start: int64): int64 =
  ## The number of steps from start to 1.
  var n = start
  while n != 1:
    n = if n mod 2 == 0: n div 2 else: 3 * n + 1
    inc result

# [snippet:nim]
proc longest(env, class: pointer, limit: cint): clonglong
    {.exportc: "Java_org_example_polyglot_Natives_nim", dynlib, cdecl.} =
  ## Returns start * 1000 + steps for the longest chain that starts below limit.
  var most = 0'i64
  for start in 1'i64 ..< limit:
    let count = steps(start)
    if count > most:
      most = count
      result = start * 1000 + count
# [/snippet]
