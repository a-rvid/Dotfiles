-- Sway Tabs: icon-only tab pills for the focused tabbed/stacked container.
-- Styled like Noctalia's workspace pills: inactive tabs are circles, the active
-- tab is a longer pill in the focused color. Tabs animate in, out and between.

local ICON = 14
local TILE_H = 20            -- pill thickness across the bar (also the circle size)
local ACTIVE_W = 44          -- active pill length
local GAP = 4                -- space between pills
local DUR_ACTIVE = 0.16      -- seconds: switching the active tab
local DUR_PRESENCE = 0.20    -- seconds: a tab appearing or disappearing
local FRAME_MS = 16          -- update rate while animating
local IDLE_MS = 50           -- update rate while idle
local MIN_REFRESH = 0.1      -- never re-read the Sway tree more often than this (s)

local entries = {}           -- ordered tabs, including ones fading out
local byId = {}
local pal = nil
local palKey = nil
local dirty = true
local pending = false
local needRefresh = true
local sinceRefresh = 1
local sincePalette = 0
local animating = false
local streamOk = false
local curInterval = nil
local visible = nil
local lastMs = nil
local clock = 0
local iconCache = {}         -- app key -> path, or false when none was found
local iconPending = {}

------------------------------------------------------------------ colors

local function settingString(key)
  if not noctalia.getSetting then
    return nil
  end
  local ok, v = pcall(noctalia.getSetting, key)
  if ok and type(v) == "string" and v ~= "" then
    return v
  end
  return nil
end

local function parseHex(h)
  if type(h) ~= "string" or #h < 7 or string.sub(h, 1, 1) ~= "#" then
    return nil
  end
  local r = tonumber(string.sub(h, 2, 3), 16)
  local g = tonumber(string.sub(h, 4, 5), 16)
  local b = tonumber(string.sub(h, 6, 7), 16)
  if not r or not g or not b then
    return nil
  end
  return { r, g, b }
end

-- A role name or #hex -> { hex = "...", rgb = {r,g,b} or nil }.
local function colorObj(value)
  local hex = value
  if string.sub(value, 1, 1) ~= "#" and noctalia.getColor then
    hex = noctalia.getColor(value) or value
  end
  return { hex = hex, rgb = parseHex(hex) }
end

local function mix(c1, c2, t)
  local a, b = c1.rgb, c2.rgb
  if not a or not b then
    return t >= 0.5 and c2.hex or c1.hex
  end
  local function ch(i)
    return math.floor(a[i] + (b[i] - a[i]) * t + 0.5)
  end
  return string.format("#%02x%02x%02x", ch(1), ch(2), ch(3))
end

-- Follows your [widget.workspaces] colors when they can be read.
local function updatePalette()
  local focusedRole = settingString("widget.workspaces.focused_color") or "primary"
  local occupiedRole = settingString("widget.workspaces.occupied_color") or "secondary"
  local onFocused = string.sub(focusedRole, 1, 1) == "#" and "on_primary" or ("on_" .. focusedRole)
  local onOccupied = string.sub(occupiedRole, 1, 1) == "#" and "on_secondary" or ("on_" .. occupiedRole)
  local p = {
    focused = colorObj(focusedRole),
    occupied = colorObj(occupiedRole),
    onFocused = colorObj(onFocused),
    onOccupied = colorObj(onOccupied),
  }
  local key = p.focused.hex .. p.occupied.hex .. p.onFocused.hex .. p.onOccupied.hex
  if key ~= palKey then
    palKey = key
    pal = p
    dirty = true
  end
end

------------------------------------------------------------------ sway tree

local function hasFocus(node)
  if node.focused then
    return true
  end
  for _, c in ipairs(node.nodes or {}) do
    if hasFocus(c) then
      return true
    end
  end
  for _, c in ipairs(node.floating_nodes or {}) do
    if hasFocus(c) then
      return true
    end
  end
  return false
end

local function focusedLeaf(node)
  if node.focused then
    return node
  end
  for _, c in ipairs(node.nodes or {}) do
    local l = focusedLeaf(c)
    if l then
      return l
    end
  end
  return nil
end

local function firstLeaf(node)
  local kids = node.nodes or {}
  if #kids == 0 then
    return node
  end
  return firstLeaf(kids[1])
end

local function appKey(leaf)
  if type(leaf.app_id) == "string" and leaf.app_id ~= "" then
    return leaf.app_id
  end
  local wp = leaf.window_properties
  if type(wp) == "table" and type(wp.class) == "string" and wp.class ~= "" then
    return wp.class
  end
  return nil
end

-- Children of the nearest tabbed/stacked ancestor of the focused node.
local function findTabs(node)
  local children = node.nodes or {}
  for _, c in ipairs(children) do
    if hasFocus(c) then
      local deeper = findTabs(c)
      if deeper then
        return deeper
      end
      if node.layout == "tabbed" or node.layout == "stacked" then
        return children
      end
      return nil
    end
  end
  return nil
end

------------------------------------------------------------------ icons

local function requestIcon(key)
  if not key or iconCache[key] ~= nil or iconPending[key] then
    return
  end
  local dir = noctalia.pluginDir()
  if not dir then
    iconCache[key] = false
    return
  end
  iconPending[key] = true
  local ok = noctalia.runAsync({ "sh", dir .. "/icon.sh", key }, function(result)
    iconPending[key] = nil
    local path = noctalia.string.trim(result.stdout or "")
    iconCache[key] = (result.exitCode == 0 and path ~= "") and path or false
    dirty = true
  end)
  if not ok then
    iconPending[key] = nil
    iconCache[key] = false
  end
end

------------------------------------------------------------------ state

-- Merge a fresh tab list into the animated entries. Tabs that disappeared stay
-- in place as "gone" entries and fade out; step() removes them when finished.
local function merge(list)
  local hadVisible = #entries > 0
  local incoming = {}
  for _, n in ipairs(list) do
    incoming[n.id] = true
  end

  local merged = {}
  for _, n in ipairs(list) do
    local e = byId[n.id]
    if e then
      e.title, e.app, e.active, e.gone = n.title, n.app, n.active, false
    else
      e = {
        id = n.id,
        title = n.title,
        app = n.app,
        active = n.active,
        gone = false,
        a = (not hadVisible and n.active) and 1 or 0,
        p = hadVisible and 0 or 1,
        tw = {},
      }
    end
    merged[#merged + 1] = e
  end

  for i, e in ipairs(entries) do
    if not incoming[e.id] then
      e.gone = true
      e.active = false
      table.insert(merged, math.min(i, #merged + 1), e)
    end
  end

  entries = merged
  byId = {}
  for _, e in ipairs(entries) do
    byId[e.id] = e
  end
  dirty = true
end

local function refresh()
  pending = true
  local ok = noctalia.runAsync({ "swaymsg", "-t", "get_tree" }, function(result)
    pending = false
    if result.exitCode ~= 0 or result.timedOut or result.stdoutTruncated then
      return -- keep the last known tabs
    end
    local tree = noctalia.json.decode(result.stdout)
    if type(tree) ~= "table" then
      return
    end
    local list = findTabs(tree)
    local out = {}
    for _, c in ipairs(list or {}) do
      local active = hasFocus(c)
      local leaf = (active and focusedLeaf(c)) or firstLeaf(c)
      local title = type(leaf.name) == "string" and leaf.name or "split"
      local app = appKey(leaf)
      requestIcon(app)
      out[#out + 1] = { id = c.id, title = title, active = active, app = app }
    end
    merge(out)
  end)
  if not ok then
    pending = false
  end
end

------------------------------------------------------------------ animation

local function ease(t)
  local u = 1 - t
  return 1 - u * u * u
end

-- Drive e[key] toward target with a fixed-duration eased tween.
-- Returns changed, moving.
local function advance(e, key, target, dur)
  local tw = e.tw[key]
  if not tw or tw.to ~= target then
    if not tw and e[key] == target then
      return false, false
    end
    tw = { from = e[key], to = target, t0 = clock }
    e.tw[key] = tw
  end
  local old = e[key]
  local t = (clock - tw.t0) / dur
  if t >= 1 then
    e[key] = tw.to
    e.tw[key] = nil
    return old ~= e[key], false
  end
  e[key] = tw.from + (tw.to - tw.from) * ease(t)
  return true, true
end

local function step()
  local changed, moving = false, false
  local kept = {}
  for _, e in ipairs(entries) do
    local c1, m1 = advance(e, "a", e.active and 1 or 0, DUR_ACTIVE)
    local c2, m2 = advance(e, "p", e.gone and 0 or 1, DUR_PRESENCE)
    if c1 or c2 then
      changed = true
    end
    if e.gone and e.p == 0 and not m2 then
      byId[e.id] = nil
      changed = true
    else
      kept[#kept + 1] = e
      if m1 or m2 then
        moving = true
      end
    end
  end
  if #kept ~= #entries then
    entries = kept
  end
  return changed, moving
end

------------------------------------------------------------------ drawing

local function setVisible(v)
  if visible ~= v then
    visible = v
    barWidget.setVisible(v)
  end
end

local function tile(e, vertical)
  local icon = e.app and iconCache[e.app]
  local iconScale = 0.92 + 0.12 * e.a
  local image
  if icon then
    image = ui.image({ path = icon, width = ICON, height = ICON, fit = "contain" })
  else
    image = ui.glyph({
      name = "app-window",
      size = ICON,
      scale = iconScale,
      color = mix(pal.onOccupied, pal.onFocused, e.a),
    })
  end

  local length = (TILE_H + (ACTIVE_W - TILE_H) * e.a) * e.p
  local id = e.id
  local props = {
    key = "tab" .. tostring(id),
    align = "center",
    justify = "center",
    radius = math.min(TILE_H / 2, length / 2),
    fill = mix(pal.occupied, pal.focused, e.a),
    opacity = e.p,
    tooltip = e.title, -- hover only; delete this line to drop it
    onClick = function()
      noctalia.runAsync({ "swaymsg", string.format("[con_id=%d] focus", id) })
    end,
  }
  if vertical then
    props.width = TILE_H
    props.height = length
  else
    props.width = length
    props.height = TILE_H
  end
  return ui.row(props, { image })
end

local function render()
  if #entries == 0 then
    setVisible(false)
    return
  end
  setVisible(true)
  local vertical = barWidget.isVertical()
  local kids = {}
  for _, e in ipairs(entries) do
    kids[#kids + 1] = tile(e, vertical)
  end
  local container = vertical and ui.column or ui.row
  barWidget.render(container({ gap = GAP, align = "center" }, kids))
end

local function frameDt(nominal)
  if noctalia.nowMs then
    local now = noctalia.nowMs()
    local dt = lastMs and (now - lastMs) / 1000 or nominal
    lastMs = now
    return math.min(math.max(dt, 0), 0.1)
  end
  return nominal
end

-- Sway pushes window/workspace events; each one schedules a refresh.
streamOk = noctalia.runStream("swaymsg -t subscribe -m '[\"window\",\"workspace\"]'", function(_line)
  needRefresh = true
end)

function update()
  local interval = animating and FRAME_MS or IDLE_MS
  if interval ~= curInterval then
    curInterval = interval
    noctalia.setUpdateInterval(interval)
  end
  local dt = frameDt(interval / 1000)
  clock += dt
  sinceRefresh += dt
  sincePalette += dt

  if not pal or sincePalette >= 1 then
    sincePalette = 0
    updatePalette()
  end

  if sinceRefresh >= 2 or (not streamOk and sinceRefresh >= 0.3) then
    needRefresh = true
  end
  if needRefresh and not pending and sinceRefresh >= MIN_REFRESH then
    needRefresh = false
    sinceRefresh = 0
    refresh()
  end

  local changed, moving = step()
  animating = moving
  if changed or dirty then
    dirty = false
    render()
  end
end