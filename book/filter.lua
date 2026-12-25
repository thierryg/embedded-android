-- filter.lua - Pandoc filter used to build the book.
--
--  * ```{.c include="02-latency/latency.c"}``` inserts a file from examples/,
--    so the code printed in the book is the code that is compiled and tested.
--    With snippet="name", only the lines between  [snippet:name]  and
--    [/snippet]  comment markers are inserted.
--  * Inline code such as `open()`, `SIGINT`, `EINTR`, `O_CLOEXEC`, `struct stat`
--    or `/proc/self/maps` is added to the index automatically.
--  * [text]{.idx} prints text and indexes it; []{.idx key="main!sub"} only indexes.
--  * ::: note / tip / warning / portability / history / exercises -> colored boxes.
--  * ::: theorem / lemma / corollary / definition / example / proof -> numbered,
--    with an optional title="..." and an identifier: see [the theorem](#thm-x).
--  * [text](#some-id) gets a page number appended.
local examples = os.getenv("BOOK_EXAMPLES") or "../examples"

local function esc(s)
  local map = { ["\\"]="\\textbackslash{}", ["{"]="\\{", ["}"]="\\}", ["$"]="\\$",
    ["&"]="\\&", ["#"]="\\#", ["%"]="\\%", ["_"]="\\_", ["^"]="\\textasciicircum{}",
    ["~"]="\\textasciitilde{}" }
  return (s:gsub("[\\{}$&#%%_^~]", map))
end

-- Escape makeindex specials after LaTeX escaping.
local function idxesc(s) return (s:gsub('(["!@|])', '"%1')) end

local function index_code(sort, shown)
  local text = idxesc(esc(shown))
  if #shown >= 30 then text = text:gsub("(%w)([._])(%w)", "%1%2\\allowbreak{}%3"):gsub("\\_(%w)", "\\_\\allowbreak{}%1") end
  return "\\index{" .. idxesc(esc(sort)) .. "@\\texttt{" .. text .. "}}"
end

local constant = { "^SIG[A-Z0-9]+$", "^E[A-Z0-9]+$", "^O_[A-Z]+$", "^[A-Z]+_[A-Z0-9_]+$" }
local not_errno = { ELF = true, EOF = true, EXIT = true, END = true, EXAMPLES = true }

local function index_for(t)
  local fn = t:match("^([%a_][%w_]*)%(%)$")
  if fn then return index_code(fn, fn .. "()") end
  if t:match("^struct [%w_]+$") then return index_code(t:sub(8), t) end
  if t:match("^/proc/[%w_/<>%.%-]+$") or t:match("^/sys/[%w_/<>%.%-]+$")
    or t:match("^/dev/[%w_/<>%.%-]+$") or t:match("^ro%.[%w_%.]+$") then
    return index_code(t, t)
  end
  if t:match("^<[%w_/]+%.h>$") then return index_code(t:sub(2, -2), t) end
  for _, p in ipairs(constant) do
    if t:match(p) and not not_errno[t] then return index_code(t, t) end
  end
  return ""
end

local function code(el)
  local out = esc(el.text)
  -- Let long identifiers and paths break at natural points.
  out = out:gsub("\\_", "\\_\\allowbreak{}"):gsub("([/,|=])", "%1\\allowbreak{}")
  -- As a last resort, a long word also breaks after a dot, and between the parts of a camelCase name.
  for word in el.text:gmatch("%S+") do
    if #word >= 16 then
      out = out:gsub("(%w)%.(%a)", "%1.\\penalty300{}%2"):gsub("(%l)(%u)", "%1\\penalty500{}%2")
      break
    end
  end
  return pandoc.RawInline("latex", "\\texttt{" .. out .. "}" .. index_for(el.text))
end

local function span(el)
  if not el.classes:includes("idx") then return nil end
  local key = el.attributes.key or pandoc.utils.stringify(el.content)
  local parts = {}
  for p in (key .. "!"):gmatch("([^!]*)!") do parts[#parts + 1] = idxesc(esc(p)) end
  local out = pandoc.List(el.content)
  out:insert(pandoc.RawInline("latex", "\\index{" .. table.concat(parts, "!") .. "}"))
  return out
end

local function link(el)
  if el.target:sub(1, 1) ~= "#" then return nil end
  return { el, pandoc.RawInline("latex", "~(p.~\\pageref{" .. el.target:sub(2) .. "})") }
end

-- ```{.seq caption="TCP handshake"}``` draws a UML sequence diagram:
--     participants: Client, Kernel, Server
--     Client -> Server: SYN              solid arrow (call, message)
--     Server --> Client: SYN+ACK         dashed arrow (reply, wake-up)
--     Server: blocked in accept()        note on one lifeline
--     == data transfer ==                separator
local function trim(x) return (x:gsub("^%s+", ""):gsub("%s+$", "")) end
--- wrap TEXT into lines of at most WIDTH characters; returns the list of lines.
local function wrap(text, width)
  local lines, cur = {}, ""
  for w in text:gmatch("%S+") do
    if cur ~= "" and utf8.len(cur) + 1 + utf8.len(w) > width then lines[#lines+1] = cur; cur = w
    else cur = cur == "" and w or cur .. " " .. w end
  end
  lines[#lines+1] = cur
  return lines
end

local function seq(el)
  local names, pos, body, y = {}, {}, {}, 0.55
  local text, n = el.text, 0
  local list = text:match("participants:%s*([^\n]*)")
  if not list then error("filter.lua: seq block without participants") end
  for p in (list .. ","):gmatch("([^,]*),") do
    n = n + 1; names[n] = trim(p); pos[names[n]] = n
  end
  local gap = math.min(5.2, 14.4 / math.max(n, 2))
  local function x(i) return string.format("%.2f", (i - 1) * gap) end
  local function at(name, line)
    return pos[trim(name)] or error("filter.lua: unknown participant in: " .. line)
  end
  for line in (text .. "\n"):gmatch("([^\n]*)\n") do
    line = trim(line)
    local a, arrow, b, msg = line:match("^(.-)%s*(%-%-?>)%s*([^:]-)%s*:%s*(.*)$")
    local sep = line:match("^==%s*(.-)%s*==$")
    if line == "" or line:match("^participants:") then -- nothing to draw
    elseif sep then
      y = y + 0.75
      body[#body+1] = ("\\draw[black!35] (%.2f,-%.2f) -- (%s,-%.2f) node[midway,fill=white,font=\\sffamily\\scriptsize\\bfseries] {%s};")
        :format(-gap*0.45, y, string.format("%.2f", (n-1)*gap + gap*0.45), y, esc(sep))
    elseif a then
      local i, j = at(a, line), at(b, line)
      -- a long message takes several lines above its arrow
      local ls = wrap(msg, math.floor(math.max(math.abs(i - j), 1) * gap * 6.2))
      for k, l in ipairs(ls) do ls[k] = esc(l) end
      msg = table.concat(ls, "\\\\\\relax ")
      y = y + 0.72 + 0.29 * (#ls - 1)
      local st = arrow == "->" and "" or ",dashed"
      if i == j then
        body[#body+1] = ("\\draw[-{Latex}%s] (%s,-%.2f) -- ++(0.5,0) -- ++(0,-0.3) node[midway,right,seqmsg] {%s} -- ++(-0.5,0);"):format(st, x(i), y, msg)
        y = y + 0.3
      else
        body[#body+1] = ("\\draw[-{Latex}%s] (%s,-%.2f) -- (%s,-%.2f) node[midway,above,seqmsg,fill=white,inner sep=1pt,yshift=1pt] {%s};"):format(st, x(i), y, x(j), y, msg)
      end
    else
      local who, note = line:match("^([^:]+):%s*(.*)$")
      if not who then error("filter.lua: cannot parse seq line: " .. line) end
      -- the height of the box depends on the number of lines
      local h = 0.2 + 0.29 * #wrap(note, math.floor(gap * 0.82 * 5.6))
      y = y + 0.2
      body[#body+1] = ("\\node[seqnote,anchor=north] at (%s,-%.2f) {%s};"):format(x(at(who, line)), y, esc(note))
      y = y + h
    end
  end
  y = y + 0.4
  local o = { "\\begin{figure}\\centering\\begin{tikzpicture}[seqmsg/.style={font=\\ttfamily\\scriptsize,align=center},"
    .. "seqnote/.style={draw=orange!60!black,fill=orange!8,font=\\sffamily\\scriptsize,inner sep=2.5pt,align=center,text width=" .. string.format("%.2f", gap*0.82) .. "cm},"
    .. "seqhead/.style={draw=blue!50!black,fill=blue!6,font=\\sffamily\\small\\bfseries,minimum height=6mm,inner xsep=5pt}]" }
  for i, nm in ipairs(names) do
    o[#o+1] = ("\\draw[black!45,densely dashed] (%s,0) -- (%s,-%.2f);\\node[seqhead] at (%s,0) {%s};"):format(x(i), x(i), y, x(i), esc(nm))
  end
  for _, l in ipairs(body) do o[#o+1] = l end
  o[#o+1] = "\\end{tikzpicture}"
  if el.attributes.caption then o[#o+1] = "\\caption{" .. esc(el.attributes.caption) .. "}" end
  if el.identifier ~= "" then o[#o+1] = "\\label{" .. el.identifier .. "}" end
  o[#o+1] = "\\end{figure}"
  return pandoc.RawBlock("latex", table.concat(o, "\n"))
end

-- ```{.gantt caption="..." end="20" step="5"}``` draws a schedule, one row per line:
--     T1: 0-1 4-5 8-9 ; up 0 4 8 ; down 4 8 12
-- An interval may end with a letter: c = in a critical section, b = blocked,
-- p = with an inherited priority, l = latency. "up" marks releases, "down" deadlines.
local gantt_fill = { [""] = "blue!35", c = "orange!60", b = "white", p = "green!45!black!40", l = "red!45" }
local function gantt(el)
  local last = tonumber(el.attributes["end"])
  local step = tonumber(el.attributes.step or "1")
  local unit = 12.6 / last
  local rows, out = {}, {}
  for line in (el.text .. "\n"):gmatch("([^\n]*)\n") do
    local name, rest = line:match("^%s*([^:]+):%s*(.*)$")
    if name then rows[#rows + 1] = { name, rest } end
  end
  local function add(...) out[#out + 1] = string.format(...) end
  local used = {}
  for i, row in ipairs(rows) do
    local y = -(i - 1) * 1.15
    add("\\draw[black!60] (0,%.2f) -- (%.2f,%.2f);\\node[left,font=\\sffamily\\footnotesize] at (-0.1,%.2f) {%s};",
      y, last * unit + 0.2, y, y + 0.25, row[2] and trim(row[1]):find("^%$") and trim(row[1]) or esc(trim(row[1])))
    for part in (row[2] .. ";"):gmatch("([^;]*);") do
      part = trim(part)
      local mark, list = part:match("^(%a+)%s+(.*)$")
      if mark == "up" or mark == "down" then
        for t in list:gmatch("%S+") do
          local x = tonumber(t) * unit
          if mark == "up" then add("\\draw[-{Latex[length=1.6mm]},thick] (%.3f,%.2f) -- (%.3f,%.2f);", x, y, x, y + 0.78)
          else x = x - 0.06; add("\\draw[-{Latex[length=1.6mm]},thick,red!70!black] (%.3f,%.2f) -- (%.3f,%.2f);", x, y + 0.78, x, y) end
        end
      else
        for a, b, kind in part:gmatch("([%d%.]+)%-([%d%.]+)(%a?)") do
          local fill = gantt_fill[kind] or error("filter.lua: unknown kind of interval " .. kind)
          used[kind] = true
          add("\\draw[fill=%s%s] (%.3f,%.2f) rectangle (%.3f,%.2f);", fill, kind == "b" and ",densely dashed" or "",
            tonumber(a) * unit, y, tonumber(b) * unit, y + 0.5)
        end
      end
    end
  end
  local base = -(#rows - 1) * 1.15 - 0.12
  for t = 0, last, step do
    add("\\draw[black!60] (%.3f,%.2f) -- ++(0,-0.1) node[below,font=\\sffamily\\scriptsize] {%g};", t * unit, base + 0.12, t)
  end
  local names = { c = "critical section", b = "blocked", p = "inherited priority", l = "latency" }
  local x = 0
  for _, k in ipairs({ "c", "b", "p", "l" }) do
    if used[k] then
      add("\\draw[fill=%s%s] (%.2f,%.2f) rectangle ++(0.35,0.22) node[right,font=\\sffamily\\scriptsize,yshift=-3pt] {%s};",
        gantt_fill[k], k == "b" and ",densely dashed" or "", x, base - 0.85, names[k])
      x = x + 3.2
    end
  end
  return "\\begin{tikzpicture}\n" .. table.concat(out, "\n") .. "\n\\end{tikzpicture}"
end

-- ```{.plot caption="..." x="0 1 0.2 Utilization" y="0 1 0.2 Accepted"}``` draws
-- curves: min, max, step and title of each axis, then "name: x,y x,y ..." per line.
-- A name that starts with "bar " draws vertical bars; ylog="1" uses a log scale.
local plot_style = { "blue!70!black", "red!70!black,dashed", "green!50!black,dotted", "orange!80!black,dash dot",
  "violet,densely dashed", "black!70,densely dotted" }
local W0 = 11.5     -- width of a plot, in centimeters
local function plot(el)
  local function axis(a)
    local lo, hi, st, title = a:match("^(%S+)%s+(%S+)%s+(%S+)%s+(.*)$")
    return tonumber(lo), tonumber(hi), tonumber(st), title
  end
  local x0, x1, xs, xt = axis(el.attributes.x)
  local y0, y1, ys, yt = axis(el.attributes.y)
  local log = el.attributes.ylog
  if log and ys <= 1 then ys = 10 end     -- on a log scale the step is a factor
  -- the width of the bars: 70 % of the smallest distance between two of them, between 2 and 16 points
  local bars, width = {}, 16
  for list in ("\n" .. el.text .. "\n"):gmatch("\n%s*bar [^:\n]*:([^\n]*)") do
    for a in list:gmatch("([%d%.eE%+%-]+),") do bars[#bars + 1] = tonumber(a) end
  end
  table.sort(bars)
  for i = 2, #bars do
    local gap = (bars[i] - bars[i - 1]) / (x1 - x0) * W0 * 28.45 * 0.7
    if gap > 0 then width = math.min(width, gap) end
  end
  local barstyle = ("line width=%.1fpt,opacity=0.55"):format(math.max(width, 2.2))
  local W, H = W0, tonumber(el.attributes.height or "6")
  local function X(v) return (v - x0) / (x1 - x0) * W end
  local function Y(v)
    if log then return math.log(math.max(v, y0) / y0) / math.log(y1 / y0) * H end
    return (v - y0) / (y1 - y0) * H
  end
  local o = {}
  local function add(...) o[#o + 1] = string.format(...) end
  for i = 0, math.floor((x1 - x0) / xs + 1e-9) do
    local v = x0 + i * xs
    add("\\draw[black!12] (%.3f,0) -- (%.3f,%.2f);\\node[below,font=\\sffamily\\scriptsize] at (%.3f,-0.05) {%g};", X(v), X(v), H, X(v), v)
  end
  local v = y0
  while v <= y1 * (1 + 1e-9) do
    add("\\draw[black!12] (0,%.3f) -- (%.2f,%.3f);\\node[left,font=\\sffamily\\scriptsize] at (-0.05,%.3f) {%g};", Y(v), W, Y(v), Y(v), v)
    if log then v = v * ys else v = v + ys end
  end
  add("\\draw[black!70] (0,0) rectangle (%.2f,%.2f);", W, H)
  add("\\node[font=\\sffamily\\footnotesize] at (%.2f,-0.75) {%s};", W / 2, esc(xt))
  add("\\node[font=\\sffamily\\footnotesize,rotate=90] at (-1.05,%.2f) {%s};", H / 2, esc(yt))
  local n = 0
  for line in (el.text .. "\n"):gmatch("([^\n]*)\n") do
    local name, list = line:match("^%s*([^:]+):%s*(.*)$")
    if name then
      n = n + 1
      local style = plot_style[(n - 1) % #plot_style + 1]
      local bar = name:match("^bar (.*)")
      local points = {}
      for a, b in list:gmatch("([%d%.eE%+%-]+),([%d%.eE%+%-]+)") do
        a, b = tonumber(a), tonumber(b)
        if bar then add("\\draw[%s,%s] (%.3f,0) -- (%.3f,%.3f);", style, barstyle, X(a), X(a), Y(b))
        else points[#points + 1] = ("(%.3f,%.3f)"):format(X(a), Y(b)) end
      end
      if not bar then add("\\draw[%s,thick] plot coordinates {%s};", style, table.concat(points, " ")) end
      add("\\draw[%s,%s] (%.2f,%.2f) -- ++(0.6,0) node[right,font=\\sffamily\\scriptsize,black] {%s};", style,
        bar and "line width=2.2pt,opacity=0.55" or "thick", ((n - 1) % 3) * 4, -1.25 - 0.4 * math.floor((n - 1) / 3), esc(bar or name))
    end
  end
  return "\\begin{tikzpicture}\n" .. table.concat(o, "\n") .. "\n\\end{tikzpicture}"
end

-- ```{.stack caption="..." #fig-x}``` draws layers, from top to bottom, one per line:
--     Framework [green]: ActivityManager | WindowManager *2 | `libbinder`
--     -- Binder --
-- "*2" makes a cell twice as wide, backticks select the typewriter font, and a line
-- between double dashes draws a boundary. Colors: gray, blue, green, orange, red, violet, teal.
local stack_width = 11.9
local function stack(el)
  local o, y, i = {}, 0, 0
  local cycle = { "blue", "teal", "green", "orange", "violet", "red" }
  local function add(...) o[#o + 1] = string.format(...) end
  for line in (el.text .. "\n"):gmatch("([^\n]*)\n") do
    line = trim(line)
    local bound = line:match("^%-%-%s*(.-)%s*%-%-$")
    local head, rest = line:match("^([^:]+):%s+(.*)$")
    if bound then
      y = y + 0.32
      add("\\draw[densely dashed,black!60] (0,-%.2f) -- (14.6,-%.2f) node[midway,fill=white,font=\\sffamily\\scriptsize\\itshape] {%s};", y, y, esc(bound))
      y = y + 0.32
    elseif head then
      i = i + 1
      local name, color = head:match("^(.-)%s*%[(%a+)%]$")
      name = name or head; color = color or cycle[(i - 1) % #cycle + 1]
      local cells, total, rows = {}, 0, 1
      for c in (rest .. "|"):gmatch("([^|]*)|") do
        local text, n = trim(c):match("^(.-)%s*%*(%d+)$")
        n = tonumber(n or 1); text = text or trim(c)
        cells[#cells + 1] = { text, n }; total = total + n
      end
      for _, c in ipairs(cells) do
        local mono = c[1]:match("^`(.*)`$")
        c.w = (stack_width - 0.1) * c[2] / total - 0.1
        local room = math.max(4, math.floor(c.w * (mono and 5.4 or 6.3)))
        local plain = mono or c[1]:gsub("`", "")
        -- a long path or identifier may continue on the next line after "/", "_" or "."
        plain = plain:gsub("%S+", function(word)
          if utf8.len(word) <= room then return word end
          local parts, cur = {}, ""
          for piece in word:gmatch("[^/_%.]*[/_%.]?") do
            if cur ~= "" and #cur + #piece > room then parts[#parts + 1] = cur; cur = piece else cur = cur .. piece end
          end
          parts[#parts + 1] = cur
          return table.concat(parts, " ")
        end)
        c.lines = wrap(plain, room)
        for k, l in ipairs(c.lines) do c.lines[k] = esc(l) end
        c.font = mono and "\\ttfamily" or "\\sffamily"
        rows = math.max(rows, #c.lines)
      end
      local label = wrap(name, 15)
      rows = math.max(rows, #label)
      for k, l in ipairs(label) do label[k] = esc(l) end
      local h, x = 0.3 + 0.3 * rows, 2.8
      add("\\fill[%s!7] (0,-%.2f) rectangle (14.6,-%.2f);", color, y, y + h + 0.2)
      add("\\node[anchor=west,align=left,font=\\sffamily\\scriptsize\\bfseries] at (0.05,-%.2f) {%s};", y + h / 2 + 0.1, table.concat(label, "\\\\\\relax "))
      for _, c in ipairs(cells) do
        add("\\draw[fill=%s!20,draw=%s!60!black,rounded corners=1pt] (%.2f,-%.2f) rectangle (%.2f,-%.2f) node[midway,align=center,font=%s\\scriptsize] {%s};",
          color, color, x, y + 0.1, x + c.w, y + h + 0.1, c.font, table.concat(c.lines, "\\\\\\relax "))
        x = x + c.w + 0.1
      end
      y = y + h + 0.28
    elseif line ~= "" then error("filter.lua: cannot parse stack line: " .. line) end
  end
  return "\\begin{tikzpicture}\n" .. table.concat(o, "\n") .. "\n\\end{tikzpicture}"
end

-- Wrap a drawing into a figure with its caption and label.
local function figure(el, picture)
  local o = { "\\begin{figure}\\centering", picture }
  if el.attributes.caption then o[#o + 1] = "\\caption{" .. esc(el.attributes.caption) .. "}" end
  if el.identifier ~= "" then o[#o + 1] = "\\label{" .. el.identifier .. "}" end
  o[#o + 1] = "\\end{figure}"
  return pandoc.RawBlock("latex", table.concat(o, "\n"))
end

local function codeblock(el)
  if el.classes:includes("gantt") then return figure(el, gantt(el)) end
  if el.classes:includes("plot") then return figure(el, plot(el)) end
  if el.classes:includes("stack") then return figure(el, stack(el)) end
  if el.classes:includes("seq") then return seq(el) end
  local file = el.attributes.include
  if not file then return nil end
  local f = io.open(examples .. "/" .. file, "r")
  if not f then error("filter.lua: cannot open included file " .. file) end
  local text = f:read("a"); f:close()
  local snip = el.attributes.snippet
  if snip then
    local a = text:find("[snippet:" .. snip .. "]", 1, true)
    if not a then error("filter.lua: no snippet " .. snip .. " in " .. file) end
    local s = text:find("\n", a, true) + 1
    local e = text:find("[/snippet]", s, true)
    text = text:sub(s, e - 1):gsub("[^\n]*$", "")
  end
  -- Never print the markers themselves.
  local lines = {}
  for l in (text:gsub("%s+$", "") .. "\n"):gmatch("([^\n]*)\n") do
    if not l:find("[snippet:", 1, true) and not l:find("[/snippet]", 1, true) then
      lines[#lines + 1] = l:gsub("\t", "    ")
    end
  end
  el.text = table.concat(lines, "\n")
  el.attributes = {}
  return { pandoc.RawBlock("latex", "\\listingtitle{examples/" .. esc(file) .. "}"), el }
end

-- Give each table column a width that suits its content. Pipe tables would
-- otherwise get widths proportional to the dashes of the separator line.
local function celllen(blocks)
  local n = 0
  pandoc.walk_block(pandoc.Div(blocks), {
    Str = function(e) n = n + utf8.len(e.text) end,
    Space = function() n = n + 1 end, SoftBreak = function() n = n + 1 end,
    Code = function(e) n = n + utf8.len(e.text) * 1.15 end })
  return n
end
local LINE = 88 -- characters that fit on a line of a table
local function fit(t)
  local want, k = {}, #t.aligns
  for i = 1, k do want[i] = 4 end
  local all = { t.headers }
  for _, r in ipairs(t.rows) do all[#all + 1] = r end
  for _, r in ipairs(all) do
    for i, c in ipairs(r) do want[i] = math.max(want[i], celllen(c) + 2) end
  end
  local sum = 0
  for i = 1, k do sum = sum + want[i] end
  local w = {}
  if sum <= LINE then
    for i = 1, k do w[i] = 0 end -- natural width
  else
    -- Narrow columns get what they need; the others share the rest.
    local left, open = LINE, {}
    for i = 1, k do open[i] = true end
    local n, again = k, true
    while again do
      again = false
      for i = 1, k do
        if open[i] and want[i] <= left / n then
          w[i] = want[i]; open[i] = false
          left = left - want[i]; n = n - 1; again = true
        end
      end
    end
    local rest = 0
    for i = 1, k do if open[i] then rest = rest + math.sqrt(want[i]) end end
    for i = 1, k do if open[i] then w[i] = left * math.sqrt(want[i]) / rest end end
    for i = 1, k do w[i] = w[i] / LINE * 0.97 end
  end
  t.widths = w
  -- ": Caption {#tbl-x}": older versions of Pandoc leave the identifier in the text.
  local c = t.caption
  local id = #c > 0 and c[#c].t == "Str" and c[#c].text:match("^{#([%w-]+)}$")
  if id then
    c[#c] = pandoc.RawInline("latex", "\\label{" .. id .. "}")
    if #c > 1 and (c[#c - 1].t == "Space" or c[#c - 1].t == "SoftBreak") then table.remove(c, #c - 1) end
    t.caption = c
  end
  return t
end
local function tbl(el)
  if pandoc.utils.to_simple_table then
    return pandoc.utils.from_simple_table(fit(pandoc.utils.to_simple_table(el)))
  end
  return fit(el)
end

local boxes = { note = "Note", tip = "Tip", warning = "Warning",
  portability = "Portability", history = "From the 2014 course",
  exercises = "Exercises" }
local theorems = { "theorem", "lemma", "corollary", "definition", "example", "proof" }
local function div(el)
  -- ::: {.theorem #thm-x title="Liu and Layland"}  -> numbered LaTeX environment
  for _, name in ipairs(theorems) do
    if el.classes:includes(name) then
      local title = el.attributes.title and "[" .. esc(el.attributes.title) .. "]" or ""
      local label = el.identifier ~= "" and "\\label{" .. el.identifier .. "}" or ""
      local out = pandoc.List({ pandoc.RawBlock("latex", "\\begin{" .. name .. "}" .. title .. label) })
      out:extend(el.content)
      local last = out[#out]
      if last.t == "Para" then -- keeps the end mark of a proof on its last line
        last.content:insert(pandoc.RawInline("latex", "\\end{" .. name .. "}"))
        out[#out] = last
      else
        out:insert(pandoc.RawBlock("latex", "\\end{" .. name .. "}"))
      end
      return out
    end
  end
  for cls, title in pairs(boxes) do
    if el.classes:includes(cls) then
      local out = pandoc.List({ pandoc.RawBlock("latex",
        "\\begin{lsp" .. cls .. "}{" .. (el.attributes.title and esc(el.attributes.title) or title) .. "}") })
      out:extend(el.content)
      out:insert(pandoc.RawBlock("latex", "\\end{lsp" .. cls .. "}"))
      return out
    end
  end
end

local inlines = { Code = code, Span = span, Link = link, CodeBlock = codeblock, Div = div }

-- Headings are left alone: raw LaTeX would break the table of contents.
function Pandoc(doc)
  local out = pandoc.List()
  -- Tables first, while inline code is still inline code.
  local blocks = pandoc.walk_block(pandoc.Div(doc.blocks), { Table = tbl }).content
  for i, b in ipairs(blocks) do
    if b.t == "Header" then
      -- A long table or a listing can begin on the next page and leave its heading alone on this one.
      local after = blocks[i + 1]
      if after and after.t == "Header" then after = blocks[i + 2] end
      local text = after and (after.t == "RawBlock" and after.text or "") or ""
      if b.level > 1 and after and (after.t == "Table" or after.t == "CodeBlock" or text:find("longtable") or text:find("caption{")) then
        out:insert(pandoc.RawBlock("latex", "\\Needspace{14\\baselineskip}"))
      end
      out:insert(b)
    else
      out:extend(pandoc.walk_block(pandoc.Div({ b }), inlines).content)
    end
  end
  return pandoc.Pandoc(out, doc.meta)
end
