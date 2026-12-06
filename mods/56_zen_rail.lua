local zen = require("thurbox-zen-rail.lib.zen")
local view = require("thurbox-zen-rail.lib.rail")
local peek = require("thurbox-zen-rail.lib.peek")

return {
  name = zen.OWNER,
  slot = "float",
  floats = true,
  focusable = false,
  decorates = "center",

  events = { "session.status" },

  keys = {
    {
      key = "alt+j",
      action = "zen_rail.jump",
      desc = "jump to the next session that needs you, or back when none does",
      scope = "global",
      group = "Navigation",
    },
  },

  commands = {
    { action = "zen_rail.peek", desc = "zen rail: peek at another session without leaving yours" },
    {
      action = "zen_rail.jump",
      desc = "zen rail: jump to the next session that needs you, or back when none does",
    },
  },

  pills = {
    { action = "zen_rail.jump", label = "Jump", priority = 4 },
  },

  decorate = view.beside_rail,

  render = peek.render,

  on_key = peek.on_key,

  ui_state = function()
    return { peek_open = peek.peeked() ~= nil, rail_open = zen.rail_cols() ~= nil }
  end,

  on_event = function(name, payload)
    if name ~= "session.status" or not zen.rail_cols() then
      return
    end
    zen.raise(payload)
  end,

  on_action = function(action)
    if action == "zen_rail.jump" then
      zen.jump()
    elseif action == "zen_rail.peek" then
      peek.toggle()
    else
      return false
    end
    return true
  end,
}
