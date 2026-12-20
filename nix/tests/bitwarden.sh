#!/usr/bin/env bash
set -euo pipefail

plugin=${1:?Pass the patched Bitwarden plugin directory}
tmp=$(mktemp -d)
trap 'rm -f "$tmp/service.luau" "$tmp/launcher.luau"; rmdir "$tmp"' EXIT

cat >"$tmp/service.luau" <<'LUA'
local calls, notices, panels = {}, {}, {}
local clipboard = ""
local failStart = false
local failCopy = false
local lastMime
noctalia = {
  setUpdateInterval = function() end,
  state = { set = function() end, watch = function() end },
  getConfig = function(key)
    if key == "clear_clipboard_seconds" then return 1 end
    if key == "notify_on_copy" then return false end
  end,
  tr = function(key) return key end,
  log = function() end,
  notifyError = function(_, message) table.insert(notices, message) end,
  togglePanel = function(name) table.insert(panels, name) end,
  runAsync = function(command, callback)
    table.insert(calls, { command = command, callback = callback })
    return not failStart
  end,
  http = function(_, callback) callback({ ok = true, body = "{}" }) end,
  json = { decode = function() return { success = true, data = { status = "locked" } } end },
  clipboardText = function() return clipboard end,
  copyToClipboard = function(value, mime)
    lastMime = mime
    if failCopy then return false end
    if mime == "application/x-noctalia-clear-if-unchanged" then
      if clipboard == value then clipboard = "" end
    else
      clipboard = value
    end
    return true
  end,
}
LUA
cat "$plugin/service.luau" >>"$tmp/service.luau"
cat >>"$tmp/service.luau" <<'LUA'

status.bwAvailable = true
status.vault = "unauthenticated"
nextSlowPollTick = 100
onIpc("login")
assert(#calls == 1 and calls[1].command[1] == "foot" and calls[1].command[3] == "bw")
assert(calls[1].command[4] == "login")
calls[1].callback({ exitCode = 1 })
assert(not opInFlight and #notices == 1 and #panels == 0)

onIpc("login")
calls[2].callback({ exitCode = 0 })
assert(#calls == 3)
calls[3].callback({ exitCode = 0 })
assert(#calls == 4)
calls[4].callback({ exitCode = 0 })
assert(not opInFlight and #panels == 1 and panels[1] == "noctalia/bitwarden:unlock")
assert(status.vault == "locked")

onIpc("autotype", "item")
assert(#calls == 4 and #notices == 2)
failStart = true
onIpc("login")
assert(not opInFlight and #notices == 3 and #panels == 1)

status.bwAvailable = false
tickCount = 1000
clipboard = "secret"
assert(copySecret(clipboard))
assert(lastMime == "x-kde-passwordManagerHint")
update()
assert(clipboard == "secret")
update()
assert(clipboard == "")
clipboard = "secret"
scheduleClipboardClear(clipboard)
clipboard = "new content"
update()
update()
assert(clipboard == "new content")
failCopy = true
assert(not copySecret("secret"))
assert(#notices == 4)
print("Bitwarden login, autotype and clipboard tests passed")
LUA

cat >"$tmp/launcher.luau" <<'LUA'
local commands = {}
noctalia = {
  state = {
    set = function(key, value) table.insert(commands, { key = key, value = value }) end,
    get = function() return nil end,
    watch = function() end,
  },
  getConfig = function() return "pick" end,
}
LUA
cat "$plugin/launcher.luau" >>"$tmp/launcher.luau"
cat >>"$tmp/launcher.luau" <<'LUA'

itemCache = {
  { id = "first", hasFields = true },
  { id = "second", hasFields = false },
}
onActivate("item:first")
onActivate("item:second")
onActivate("item:")
assert(#commands == 2)
assert(commands[1].value.id == "first" and commands[1].value.field == "password")
assert(commands[2].value.id == "second" and commands[2].value.field == "password")
assert(commands[1].value.action == "copy" and commands[2].value.action == "copy")
print("Bitwarden launcher password selection tests passed")
LUA

luau "$tmp/service.luau" "$tmp/launcher.luau"
