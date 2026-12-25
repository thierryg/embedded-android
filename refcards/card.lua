-- card.lua - Pandoc filter: turn the Markdown of a reference card into the macros of card.tex.
--
-- A card is a list of sections (##). In a section, each row of a table is an entry: the command, then
-- its meaning. Paragraphs stay as text, code blocks as code, and block quotes become notes.
-- "size" in the header of the card is the size of the text in points: 7.6 by default.

local COLUMNS           -- characters of the monospaced font in the width of a column
local MAXIMUM = 34      -- widest left part, in characters
local NARROW = 0.86     -- width of a letter of text, compared with a character of code
local IN_TABLE, IN_TEXT = 20, 36   -- longest code that is never cut at the end of a line
local BREAKS = { [" "] = true, ["/"] = true, [","] = true, ["|"] = true, ["="] = true, [":"] = true }

-- escape TEXT: protect the special characters of LaTeX
local function escape(text)
  local special = { ["\\"] = "\\textbackslash{}", ["~"] = "\\textasciitilde{}",
    ["^"] = "\\textasciicircum{}", ["{"] = "\\{", ["}"] = "\\}" }
  return (text:gsub("[\\~^{}$&%%#_]", function(c) return special[c] or "\\" .. c end))
end

-- code TEXT KEEP: a command; the line may break after a separator, spaces are kept if KEEP
local function code(text, keep)
  local out = {}
  for c in text:gmatch(utf8.charpattern) do
    if c == " " then
      out[#out + 1] = keep and "~" or " "
    elseif c == "-" then
      out[#out + 1] = "-{}"           -- no ligature
    else
      out[#out + 1] = escape(c) .. ((BREAKS[c] and not keep) and "\\allowbreak{}" or "")
    end
  end
  return table.concat(out)
end

-- unbar TEXT: in a table, | is written \|
local function unbar(text) return (text:gsub("\\|", "|")) end

-- inlines LIST ROOM: the text of a cell or a paragraph; code of at most ROOM characters is not cut
local inlines
function inlines(list, room)
  local out = {}
  for _, el in ipairs(list) do
    if el.t == "Str" then out[#out + 1] = escape(el.text)
    elseif el.t == "Space" or el.t == "SoftBreak" then out[#out + 1] = " "
    elseif el.t == "Code" then
      local text = room == IN_TABLE and unbar(el.text) or el.text
      local box = utf8.len(text) <= room and "\\mbox" or ""
      out[#out + 1] = "\\code{" .. box .. "{" .. code(text) .. "}}"
    elseif el.t == "Strong" then out[#out + 1] = "\\textbf{" .. inlines(el.content, room) .. "}"
    elseif el.t == "Emph" then out[#out + 1] = "\\emph{" .. inlines(el.content, room) .. "}"
    elseif el.t == "Link" then out[#out + 1] = "\\href{" .. escape(el.target) .. "}{" .. inlines(el.content, room) .. "}"
    else error("not supported in a card: " .. el.t) end
  end
  return table.concat(out)
end

-- raw TEXT: a block of LaTeX
local function raw(text) return pandoc.RawBlock("latex", text) end

-- command CELL: the left cell in LaTeX, its width in characters of code, and its text;
-- words between commands are text, with narrower letters
local function command(cell)
  local text, latex, width = "", "", 0
  for _, el in ipairs(cell[1] and cell[1].content or {}) do
    local plain = unbar(el.text or " ")
    text = text .. plain
    width = width + utf8.len(plain) * (el.t == "Code" and 1 or NARROW)
    latex = latex .. (el.t == "Code" and code(plain) or "\\textrm{" .. (plain == " " and "\\ " or escape(plain)) .. "}")
  end
  return latex, math.ceil(width), text
end

-- entries TABLE: one macro for each row
local function entries(tbl)
  -- The type of a table changed in Pandoc 2.10; the simple form is the old one.
  if pandoc.utils.to_simple_table then tbl = pandoc.utils.to_simple_table(tbl) end
  local rows, lengths = {}, {}
  for _, row in ipairs(tbl.rows) do
    local latex, size, text = command(row[1])
    if not row[2][1] then error("no explanation for: " .. text) end
    local meaning = row[2][1].content
    rows[#rows + 1] = { size = size, latex = latex, meaning = inlines(meaning, IN_TABLE),
                        words = utf8.len(pandoc.utils.stringify(meaning)) }
    lengths[#lengths + 1] = size
  end
  -- The left part is wide enough for three rows out of four; the others take a line of their own.
  table.sort(lengths)
  local left = math.min(lengths[math.max(1, math.ceil(#lengths * 0.78))], MAXIMUM)
  local out = {}
  for _, row in ipairs(rows) do
    local macro, width = "\\entry", left
    if row.size > left then
      -- Both parts on one line if they fit; the letters of the text are narrower.
      if row.size + NARROW * row.words + 3 < COLUMNS then width = row.size else macro = "\\longentry" end
    end
    out[#out + 1] = string.format("%s{%.4f\\linewidth}{%s}{%s}", macro, (width + 1.6) / COLUMNS,
                                  row.latex, row.meaning)
  end
  return raw(table.concat(out, "\n") .. "\n\\cardgap")
end

-- note QUOTE: the paragraphs of a block quote, in one box
local function note(el)
  local parts = {}
  for _, block in ipairs(el.content) do parts[#parts + 1] = inlines(block.content, IN_TEXT) end
  return raw("\\cardnote{" .. table.concat(parts, "\\par ") .. "}")
end

-- listing BLOCK: lines of code, with their spaces
local function listing(el)
  local lines = {}
  for line in (el.text .. "\n"):gmatch("(.-)\n") do
    if utf8.len(line) > COLUMNS then error("line too long for a card: " .. line) end
    lines[#lines + 1] = line == "" and "\\cardstrut" or "\\cardstrut\\mbox{" .. code(line, true) .. "}"
  end
  return raw("\\cardcode{" .. table.concat(lines, "\\\\\n") .. "}")
end

function Pandoc(doc)
  local size = tonumber(doc.meta.size and pandoc.utils.stringify(doc.meta.size) or "7.6")
  COLUMNS = math.floor(74 * 7.1 / size)
  doc.meta.size = pandoc.MetaString(tostring(size))
  doc.meta.leading = pandoc.MetaString(tostring(size * 1.19))
  local kinds = {
    Table = entries, BlockQuote = note, CodeBlock = listing,
    Header = function(el) return raw("\\cardsection{" .. inlines(el.content, IN_TEXT) .. "}") end,
    Para = function(el) return raw("\\cardtext{" .. inlines(el.content, IN_TEXT) .. "}") end,
  }
  local blocks = {}
  for _, block in ipairs(doc.blocks) do
    if not kinds[block.t] then error("not supported in a card: " .. block.t) end
    blocks[#blocks + 1] = kinds[block.t](block)
  end
  return pandoc.Pandoc(blocks, doc.meta)
end
