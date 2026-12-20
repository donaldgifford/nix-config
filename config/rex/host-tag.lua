-- Prefix every session label on this server with a short host tag, so rows
-- in the Mac's Activity list say where they run: "bee · fix-login".
-- Run: rex -S HOST do host-tag.lua tag=bee --all
local tag = rex.args and rex.args.tag
if not tag or tag == "" then error("pass tag=NAME", 0) end
local prefix = tag .. " · "

local function apply(session_id, label)
  if not label or label == "" then return end
  if label:sub(1, #prefix) == prefix then return end
  -- A script can only act on a session it is attached to.
  rex.call("session.attach", { session_id = session_id })
  local _, err = rex.call("session.set_label", { session_id = session_id, label = prefix .. label })
  if err ~= nil then
    rex.log("warn", "host-tag: " .. tostring(err))
  else
    print("tagged: " .. prefix .. label)
  end
end

rex.on("session_label_changed", function(ctx, ev)
  apply(ctx.session_id, ev.label)
end)

rex.on("session_created", function(ctx, ev)
  local s = ev.session or {}
  apply(s.session_id, s.label)
end)

local list = rex.call("session.list", {})
for _, s in ipairs(list and list.sessions or {}) do
  apply(s.session_id, s.label)
end
