-- Agent panel (DESIGN-0005): a Rex block that lists every program that
-- reported a status (OSC 7501) in any session of this server, and updates
-- from events. A prototype on the undocumented Lua block API of Rex Server
-- 1.1.0-preview.2; the API was worked out by trial, so expect it to change.
-- Declared in init.lua with rex.plugin. Open one with:
--   rex block new dev.gifford.agents.panel
-- After an edit: rex config reload (restarts the plugin, keeps its blocks).
-- What we know of the API is in NOTES.md beside this file.
local order = { blocked = 1, error = 2, working = 3, done = 4, idle = 5 }
local styles = {
  blocked = rex.tui.style { fg = "yellow", bold = true },
  error = rex.tui.style { fg = "red", bold = true },
  working = rex.tui.style { fg = "cyan" },
  done = rex.tui.style { fg = "green" },
  idle = rex.tui.style { dim = true },
}
local title = rex.tui.style { bold = true }
local dim = rex.tui.style { dim = true }
local selected = rex.tui.style { reverse = true }

-- Collect one row for each terminal block that has a status record.
local function collect()
  local rows = {}
  local list, err = rex.call("session.list", {})
  if err ~= nil then rex.log("agents: session.list: " .. tostring(err)); return rows end
  for _, s in ipairs(list.sessions or {}) do
    local view, verr = rex.call("session.view", { session_id = s.session_id })
    if verr ~= nil then
      rex.log("agents: session.view " .. tostring(s.label) .. ": " .. tostring(verr))
    else
      for _, w in ipairs(view.windows or {}) do
        for _, l in ipairs(w.layers or {}) do
          for _, b in ipairs(l.blocks or {}) do
            if b.creator_name == "com.superlogical.terminal" then
              local st, serr = rex.call("block.method", { session_id = s.session_id, block_id = b.block_id, method = "program_status" })
              if serr ~= nil then
                rex.log("agents: program_status: " .. tostring(serr))
              else
                local newest
                for _, r in ipairs(st.records or {}) do
                  if not r.id and (not newest or (r.updated_at or "") > (newest.updated_at or "")) then newest = r end
                end
                if newest then
                  rows[#rows + 1] = { session = s.label or "", app = newest.effective_app or newest.app or "?",
                    state = newest.state or "?", msg = newest.msg or newest.title or "", block_id = b.block_id, session_id = s.session_id }
                end
              end
            end
          end
        end
      end
    end
  end
  table.sort(rows, function(a, b)
    local oa, ob = order[a.state] or 9, order[b.state] or 9
    if oa ~= ob then return oa < ob end
    return a.session < b.session
  end)
  return rows
end

local blocks = {} -- the open panels, by id, so events can refresh them

local function refresh(self)
  self.state.rows = collect()
  self.state.refreshed = (self.state.refreshed or 0) + 1
  local n = #self.state.rows
  if (self.state.selected or 1) > n then self.state.selected = math.max(1, n) end
  self:redraw()
end

rex.on("terminal.program_status_changed", function() for _, b in pairs(blocks) do refresh(b) end end)
rex.on("terminal.program_status_removed", function() for _, b in pairs(blocks) do refresh(b) end end)
rex.on("session_destroyed", function() for _, b in pairs(blocks) do refresh(b) end end)

rex.block_type {
  name = "dev.gifford.agents.panel",
  title = "Agents",
  description = "Programs that reported a status, across this server's sessions.",
  create = function(self)
    self.state.selected = 1
    self.state.rows = {}
    blocks[self.id] = self
    refresh(self)
  end,
  close = function(self) blocks[self.id] = nil end,
  on = {
    resize = function(self, ev) self.state.last_resize = rex.json.encode(ev or {}); self:redraw() end,
  },
  draw = function(self, frame)
    local top, body = frame:cut_top(1)
    local list, bottom = body:cut_bottom(1)
    top:print(1, 1, title("Agents"))
    top:print_right(1, dim(#self.state.rows .. " reporting · " .. frame.width .. "x" .. frame.height))
    local items = {}
    for _, r in ipairs(self.state.rows) do
      local st = styles[r.state] or dim
      items[#items + 1] = { st(r.state), r.session, r.app, dim(r.msg) }
    end
    if #items == 0 then
      list:print(1, 2, dim("No program has reported a status."))
    else
      list:list { items = items, selected = self.state.selected, selected_style = selected,
        columns = { 8, { width = "auto", max_width = 28 }, 12, "auto" } }
    end
    bottom:hints { { key = "j/k", label = "move" }, { key = "r", label = "refresh" }, { key = "q", label = "close" } }
  end,
  keys = {
    j = function(self) self.state.selected = math.min(#self.state.rows, (self.state.selected or 1) + 1) end,
    k = function(self) self.state.selected = math.max(1, (self.state.selected or 1) - 1) end,
    r = function(self) refresh(self) end,
    q = function(self) self:close() end,
  },
}
