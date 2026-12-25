// longest.js: JavaScript. The same file runs in the WebView of the system (V8, with a JIT
// compiler, in another process) and in QuickJS (an interpreter, in our process).

// [snippet:js]
// Returns start * 1000 + steps for the longest chain that starts below limit.
function longest(limit) {
  let best = 0, most = 0;
  for (let start = 1; start < limit; start++) {
    let n = start, steps = 0;
    for (; n !== 1; steps++) n = n % 2 === 0 ? n / 2 : 3 * n + 1;
    if (steps > most) [best, most] = [start, steps];
  }
  return best * 1000 + most;
}
// [/snippet]
