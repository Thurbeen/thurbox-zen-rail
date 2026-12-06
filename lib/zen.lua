local panels = require("lib.panels")
local ui = require("lib.ui")
local theme = require("lib.theme")
local session_model = require("lib.session_model")

local zen = {}

zen.OWNER = "zen-rail"
zen.RAIL_COLS = 5
zen.PICK_ROLE = "action:zen_rail.pick"

function zen.hovered()
  local hover = thurbox and thurbox.hover
  if type(hover) ~= "table" or hover.role ~= zen.PICK_ROLE then
    return nil
  end
  return hover.id
end

function zen.rail_cols()
  if panels.shown("sessions") then
    return nil
  end
  return zen.RAIL_COLS
end

local NEEDS_YOU = { blocked = true, done = true, failed = true, unreachable = true }

local ordered_cache = {}

local function before(a, b)
  local x, y = a.display_order or math.huge, b.display_order or math.huge
  if x ~= y then
    return x < y
  end
  return (a.name or "") < (b.name or "")
end

function zen.ordered()
  local sessions = (thurbox and thurbox.sessions) or {}
  if rawequal(sessions, ordered_cache.src) then
    return ordered_cache.list
  end
  local list = {}
  for index, session in ipairs(sessions) do
    list[index] = session
  end
  table.sort(list, before)
  local at = {}
  for index, session in ipairs(list) do
    at[session.id] = index
  end
  ordered_cache.src, ordered_cache.list, ordered_cache.at = sessions, list, at
  return list
end

function zen.find(id)
  if id == nil then
    return nil
  end
  local list = zen.ordered()
  local index = ordered_cache.at[id]
  return index and list[index] or nil, index
end

function zen.after(id, step, wanted)
  local list = zen.ordered()
  if #list == 0 then
    return nil
  end
  local _, at = zen.find(id)
  at = at or 0
  for offset = 1, #list do
    local session = list[(at + step * offset - 1) % #list + 1]
    if not wanted or wanted(session) then
      return session
    end
  end
  return nil
end

function zen.next_needing_you(from)
  return zen.after(from, 1, function(session)
    return session.id ~= from and NEEDS_YOU[session.status] == true
  end)
end

local BACK = "zen_rail.back"

function zen.go(id)
  store[BACK] = store.selected
  store.selected = id
  store.focus_session = id
  zen.dismiss(id)
end

function zen.jump()
  local target = zen.next_needing_you(store.selected)
  if target then
    zen.go(target.id)
    return
  end
  local back = store[BACK]
  if back and back ~= store.selected and zen.find(back) then
    zen.go(back)
    return
  end
  command("message", { text = "no session needs you" })
end

function zen.glyph(session)
  local work = session_model.pending()[session.id]
  if work then
    if work.phase == "failed" then
      return { glyph = "✗", color = theme.role("status_error") }
    end
    return { glyph = "◌", color = theme.muted }
  end
  return ui.status(
    session.status,
    zen.now_ms() / 1000,
    ui.printing(session.id),
    session.status_source
  )
end

function zen.key(action)
  local chord = ui.chord(action)
  return chord and ui.short_chord(chord) or action
end

local TOASTS = "zen_rail.toasts"
local TOAST_MS = 12000
local MAX_TOASTS = 2

local TOAST_OF = {
  blocked = { verb = "needs you", role = "status_blocked", glyph = "◆" },
  done = { verb = "finished", role = "status_done", glyph = "✓" },
  failed = { verb = "failed", role = "status_error", glyph = "✗" },
}

function zen.now_ms()
  return (thurbox and thurbox.taken_at_ms) or 0
end

function zen.toasts()
  local kept = {}
  local now = zen.now_ms()
  for _, toast in ipairs(store[TOASTS] or {}) do
    if now - (toast.at or 0) < TOAST_MS then
      kept[#kept + 1] = toast
    end
  end
  return kept
end

function zen.toast_life(toast)
  return math.max(0, 1 - (zen.now_ms() - (toast.at or 0)) / TOAST_MS)
end

function zen.raise(payload)
  local kind = TOAST_OF[payload.to]
  if not kind or not payload.session then
    return
  end
  local toasts = {}
  for _, toast in ipairs(zen.toasts()) do
    if toast.session ~= payload.session then
      toasts[#toasts + 1] = toast
    end
  end
  local session = zen.find(payload.session)
  toasts[#toasts + 1] = {
    session = payload.session,
    body = session and (session.notification or session.activity or session.state_why) or nil,
    text = (payload.name or "a session") .. " " .. kind.verb,
    role = kind.role,
    glyph = kind.glyph,
    at = zen.now_ms(),
  }
  while #toasts > MAX_TOASTS do
    table.remove(toasts, 1)
  end
  store[TOASTS] = toasts
end

function zen.dismiss(session)
  local toasts = {}
  for _, toast in ipairs(zen.toasts()) do
    if toast.session ~= session then
      toasts[#toasts + 1] = toast
    end
  end
  store[TOASTS] = #toasts > 0 and toasts or nil
end

local RAIL = "zen_rail.rows"

function zen.publish_rows(ids, spacing)
  local text = spacing .. "\n" .. table.concat(ids, "\n")
  if store[RAIL] ~= text then
    store[RAIL] = text
  end
end

function zen.rail_row(id)
  local text = store[RAIL]
  if type(text) ~= "string" then
    return nil
  end
  local spacing, at = nil, 0
  for entry in text:gmatch("[^\n]+") do
    if not spacing then
      spacing = tonumber(entry) or 1
    else
      if entry == id then
        return at * spacing
      end
      at = at + 1
    end
  end
  return nil
end

local CPU_SAMPLES = 40
local cpu = { src = nil, by_session = {} }

function zen.sample_cpu()
  local metrics = thurbox and thurbox.metrics
  local sessions = metrics and metrics.sessions
  if not sessions or rawequal(sessions, cpu.src) then
    return
  end
  cpu.src = sessions
  for id, entry in pairs(sessions) do
    local history = cpu.by_session[id] or {}
    history[#history + 1] = entry.cpu_percent or 0
    if #history > CPU_SAMPLES then
      table.remove(history, 1)
    end
    cpu.by_session[id] = history
  end
end

function zen.cpu_history(id)
  return cpu.by_session[id] or {}
end

local BARS = { "▁", "▂", "▃", "▄", "▅", "▆", "▇", "█" }

function zen.spark(values, width)
  if #values < 2 then
    return nil
  end
  local top = 1
  for _, value in ipairs(values) do
    top = math.max(top, value)
  end
  local cells = {}
  local first = math.max(1, #values - width + 1)
  for index = first, #values do
    local level = math.floor(values[index] / top * (#BARS - 1) + 0.5) + 1
    cells[#cells + 1] = BARS[level]
  end
  return string.rep(" ", width - #cells) .. table.concat(cells)
end

function zen.gauge(ratio, width)
  local filled = math.floor(math.max(0, math.min(1, ratio)) * width + 0.5)
  return string.rep("━", filled), string.rep("─", width - filled)
end

return zen
