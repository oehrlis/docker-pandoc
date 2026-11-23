-- table-rules.lua - pandoc filter enforcing the doc-template table rules at build time.
--
-- Source of truth: ai-toolkit, shared/doc-templates/filters/table-rules.lua. This is a verbatim copy
-- shipped in the image (/usr/local/share/pandoc/filters/). Do not edit here - change it in ai-toolkit
-- and run `make sync-table-rules` (AI_TOOLKIT=<path to ai-toolkit checkout>).
--
-- Usage: pandoc in.md --lua-filter shared/doc-templates/filters/table-rules.lua -o out.docx
--
-- Rules (same ids as `doc lint`, which reports file:line - a filter only sees the AST):
--   DL001 every table has a caption
--   DL002 a table has at most MAX_COLUMNS columns
--   DL003 a table cell has at most MAX_CELL_CHARS characters
-- Violations are written to stderr and the build fails (exit 1). Brand/template styling of
-- tables (font, spacing) is not done here - that belongs to the pandoc/brand template.

local MAX_COLUMNS = 4
local MAX_CELL_CHARS = 80

local failures = {}

local function fail(rule, msg)
  failures[#failures + 1] = rule .. " " .. msg
end

local function first_text(tbl)
  local header = tbl.head.rows[1]
  if header and header.cells[1] then
    return pandoc.utils.stringify(header.cells[1].contents)
  end
  return "?"
end

function Table(tbl)
  local label = "table starting with column '" .. first_text(tbl) .. "'"

  if #tbl.caption.long == 0 then
    fail("DL001", label .. " has no caption")
  end

  if #tbl.colspecs > MAX_COLUMNS then
    fail("DL002", label .. " has " .. #tbl.colspecs .. " columns, max " .. MAX_COLUMNS)
  end

  local function check_rows(rows)
    for _, row in ipairs(rows) do
      for _, cell in ipairs(row.cells) do
        local len = utf8.len(pandoc.utils.stringify(cell.contents)) or 0
        if len > MAX_CELL_CHARS then
          fail("DL003", label .. " has a cell with " .. len .. " chars, max " .. MAX_CELL_CHARS)
        end
      end
    end
  end

  check_rows(tbl.head.rows)
  for _, body in ipairs(tbl.bodies) do
    check_rows(body.body)
  end
  return nil
end

function Pandoc(doc)
  if #failures > 0 then
    for _, f in ipairs(failures) do
      io.stderr:write("table-rules: " .. f .. "\n")
    end
    os.exit(1)
  end
  return nil
end
