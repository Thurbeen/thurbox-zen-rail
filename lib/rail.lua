local theme = require("lib.theme")
local widgets = require("lib.widgets")
local zen = require("thurbox-zen-rail.lib.zen")

local LIFE_CELLS = 6
local BODY_COLS = 28

local function pulse_on()
  return math.floor(zen.now_ms() / 1000) % 2 == 0
end

local function dot(session, selected, cols)
  local status = theme.status(session.status)
  local bg = nil
  if selected then
    bg = theme.role("selection_bg")
  elseif session.status == "blocked" then
    bg = theme.tint(theme.role("status_blocked"), pulse_on() and 0.32 or 0.18)
  end
  local before = math.floor((cols - 1) / 2)
  return {
    { text = selected and "▌" or " ", style = { fg = theme.role("border_focused"), bg = bg } },
    { text = string.rep(" ", before - 1), style = { bg = bg } },
    { text = status.glyph, style = { fg = status.color, bg = bg, bold = true } },
    { text = string.rep(" ", cols - before - 1), style = { bg = bg } },
  }
end

local function rail(cols, height)
  local lines = {
    {
      { text = widgets.pad("", math.floor((cols - 1) / 2)) .. "≡", style = { fg = theme.muted } },
    },
    { { text = "" } },
  }
  local sessions = zen.ordered()
  local spaced = #lines + #sessions * 2 <= height
  local ids = {}
  for index, session in ipairs(sessions) do
    ids[index] = session.id
  end
  zen.publish_rows(ids, spaced and 2 or 1)
  local selected = store.selected
  for _, session in ipairs(sessions) do
    lines[#lines + 1] = dot(session, session.id == selected, cols)
    if spaced then
      lines[#lines + 1] = { { text = "" } }
    end
  end
  return {
    type = "text",
    len = cols,
    style = { bg = theme.tint(theme.role("border_unfocused"), 0.12) },
    text = lines,
  }
end

local function toast_runs(toast, jump_key)
  local colour = theme.role(toast.role)
  local bg = theme.tint(colour, 0.22)
  local filled, empty = zen.gauge(zen.toast_life(toast), LIFE_CELLS)
  return {
    { text = " " .. toast.glyph .. " ", style = { fg = colour, bg = bg, bold = true } },
    { text = toast.text, style = { fg = theme.text, bg = bg, bold = true } },
    {
      text = toast.body and ("  " .. widgets.truncate(toast.body, BODY_COLS)) or "",
      style = { fg = theme.muted, bg = bg },
    },
    { text = "  " .. jump_key .. " ", style = { fg = theme.hint, bg = bg, bold = true } },
    { text = filled, style = { fg = colour, bg = bg, bold = true } },
    { text = empty .. " ", style = { fg = theme.muted, bg = bg } },
    { text = " ", style = {} },
  }
end

local function with_toasts(tree)
  local toasts = zen.toasts()
  if #toasts == 0 or type(tree.frame) ~= "table" then
    return tree
  end
  local jump_key = zen.key("zen_rail.jump")
  local runs = {}
  for _, toast in ipairs(toasts) do
    for _, run in ipairs(toast_runs(toast, jump_key)) do
      runs[#runs + 1] = run
    end
  end
  local overlay = tree.frame.overlay or {}
  for _, run in ipairs(overlay.bottom_right or {}) do
    runs[#runs + 1] = run
  end
  overlay.bottom_right = runs
  tree.frame.overlay = overlay
  return tree
end

local view = {}

function view.beside_rail(tree, ctx)
  zen.sample_cpu()
  local cols = zen.rail_cols()
  if not cols then
    return tree
  end
  if not (tree.len or tree.pct or tree.fill) then
    tree.fill = 1
  end
  return {
    type = "box",
    axis = "horizontal",
    children = { rail(cols, ctx.height or 0), with_toasts(tree) },
  }
end

return view
