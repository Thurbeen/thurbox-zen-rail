local theme = require("lib.theme")
local widgets = require("lib.widgets")
local zen = require("thurbox-zen-rail.lib.zen")

local PEEK = "zen_rail.peek"
local CARD_COLS = 54
local INNER = CARD_COLS - 4
local FRAME_ROWS = 4
local HEADER_MIN_ROWS = 20
local RAIL_LEAD_ROWS = 2

local peek = {}

function peek.peeked()
  local id = store[PEEK]
  if type(id) ~= "string" then
    return nil
  end
  return zen.find(id)
end

local function line(spans)
  return { type = "text", len = 1, text = { spans } }
end

local function blank()
  return line({ { text = "" } })
end

local function joined(parts)
  local present = {}
  for _, part in ipairs(parts) do
    if part and part ~= "" then
      present[#present + 1] = part
    end
  end
  return table.concat(present, " · ")
end

local function spread(left, right, left_style, right_style)
  local room = INNER - widgets.len(right) - 1
  local shown = widgets.truncate(left, room)
  return line({
    { text = shown, style = left_style },
    { text = string.rep(" ", INNER - widgets.len(shown) - widgets.len(right)) },
    { text = right, style = right_style },
  })
end

local function agent_metrics(id)
  local metrics = thurbox and thurbox.metrics
  local entry = metrics and metrics.sessions and metrics.sessions[id]
  return entry and entry.agent
end

local function usage_line(agent)
  if not agent then
    return nil
  end
  local parts = {}
  if agent.model then
    parts[#parts + 1] = { text = agent.model, style = { fg = theme.secondary } }
  end
  if agent.cost_usd then
    parts[#parts + 1] =
      { text = string.format("  $%.2f", agent.cost_usd), style = { fg = theme.text } }
  end
  if agent.context_used_percent then
    local ratio = agent.context_used_percent / 100
    parts[#parts + 1] = { text = "  ctx ", style = { fg = theme.muted } }
    local filled, empty = zen.gauge(ratio, 8)
    parts[#parts + 1] = { text = filled, style = { fg = theme.accent, bold = true } }
    parts[#parts + 1] = { text = empty, style = { fg = theme.muted } }
    parts[#parts + 1] = {
      text = string.format(" %d%%", math.floor(agent.context_used_percent + 0.5)),
      style = { fg = theme.muted },
    }
  end
  return #parts > 0 and line(parts) or nil
end

local function wrapped(text, rows)
  local out = {}
  local rest = text
  while rest ~= "" and #out < rows do
    local piece = widgets.truncate_hard(rest, INNER)
    out[#out + 1] = piece
    rest = rest:sub(#piece + 1):gsub("^%s+", "")
  end
  return out
end

local function card(session, height)
  local status = zen.glyph(session)
  local since = session.status_since_ms
      and widgets.time_ago(session.status_since_ms):gsub(" ago$", "")
    or nil
  local children = {
    spread(
      status.glyph .. " " .. (session.name or session.id),
      joined({ session.agent, since }),
      { fg = status.color, bold = true },
      { fg = theme.muted }
    ),
    line({
      {
        text = widgets.truncate(joined({ session.repo or session.cwd, session.branch }), INNER),
        style = { fg = theme.muted },
      },
    }),
    blank(),
  }
  local usage = usage_line(agent_metrics(session.id))
  if usage then
    children[#children + 1] = usage
  end
  local what = session.notification or session.activity or session.state_why
  if what and what ~= "" then
    for _, piece in ipairs(wrapped(what, 2)) do
      children[#children + 1] = line({ { text = piece, style = { fg = theme.text } } })
    end
  else
    children[#children + 1] =
      line({ { text = session.status or "", style = { fg = status.color } } })
  end
  local spark = zen.spark(zen.cpu_history(session.id), INNER)
  if spark then
    children[#children + 1] = blank()
    children[#children + 1] = line({
      { text = spark, style = { fg = theme.tint(status.color, 0.8) or status.color } },
    })
  end
  children[#children + 1] = blank()
  children[#children + 1] = line({
    { text = "j/k", style = { fg = theme.hint, bold = true } },
    { text = " other  ", style = { fg = theme.muted } },
    { text = "enter", style = { fg = theme.hint, bold = true } },
    { text = " go  ", style = { fg = theme.muted } },
    { text = "n", style = { fg = theme.hint, bold = true } },
    { text = " needs you  ", style = { fg = theme.muted } },
    { text = "esc", style = { fg = theme.hint, bold = true } },
    { text = " close", style = { fg = theme.muted } },
  })
  local float = { cols = CARD_COLS, rows = FRAME_ROWS + #children }
  local rail = zen.rail_cols()
  if rail then
    local header_rows = (height or 0) >= HEADER_MIN_ROWS and 1 or 0
    local row = zen.rail_row(session.id) or 0
    float.at = { x = rail + 1, y = header_rows + RAIL_LEAD_ROWS + row - 2 }
  end
  return {
    float = float,
    type = "box",
    frame = {
      title = { { text = " peek ", style = { fg = theme.accent, bold = true } } },
      border_type = "rounded",
      border_style = { fg = theme.accent },
      style = { bg = theme.role("modal_bg") },
      padding = 1,
    },
    children = children,
  }
end

function peek.close()
  store[PEEK] = nil
end

function peek.show(step)
  local from = store[PEEK] or store.selected
  local current = store.selected
  local session = zen.after(from, step, function(candidate)
    return candidate.id ~= current
  end)
  store[PEEK] = session and session.id or nil
  if not session then
    command("message", { text = "no other session to peek at" })
  end
end

function peek.render(ctx)
  local session = peek.peeked()
  if not session then
    return { type = "text", text = "" }
  end
  return card(session, ctx.height)
end

local function plain(key)
  return not (key.ctrl or key.alt or key.cmd)
end

function peek.on_key(key)
  local session = peek.peeked()
  if not session then
    return false
  end
  local name = plain(key) and key.key or nil
  if name == "j" or name == "down" then
    peek.show(1)
  elseif name == "k" or name == "up" then
    peek.show(-1)
  elseif name == "enter" then
    zen.go(session.id)
    peek.close()
  elseif name == "n" then
    peek.close()
    zen.jump()
  else
    peek.close()
  end
  return true
end

function peek.open(id)
  if store[PEEK] == id then
    peek.close()
  else
    store[PEEK] = id
  end
end

function peek.toggle()
  if peek.peeked() then
    peek.close()
  else
    store[PEEK] = nil
    peek.show(1)
  end
end

return peek
