{ longest.pas: Free Pascal 3.2, target x86_64-android. The library starts the run time of Pascal
  (unit System) from its .init_array section, before the first call. }
library longest_pascal;

{ [snippet:pascal] }
{ Returns start * 1000 + steps for the longest chain that starts below limit. }
function longest(env, cls: pointer; limit: longint): int64; cdecl;
var
  start, n, steps, best, most: int64;
begin
  best := 0;
  most := 0;
  for start := 1 to limit - 1 do
  begin
    n := start;
    steps := 0;
    while n <> 1 do
    begin
      if odd(n) then n := 3 * n + 1 else n := n div 2;
      inc(steps);
    end;
    if steps > most then
    begin
      best := start;
      most := steps;
    end;
  end;
  longest := best * 1000 + most;
end;

exports
  longest name 'Java_org_example_polyglot_Natives_pascal';
{ [/snippet] }

begin
end.
