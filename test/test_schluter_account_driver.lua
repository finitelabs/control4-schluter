-- The schluter account driver against a scripted client: its write path (a companion's write, the read-back
-- after it) and its sign-in loop (a session Schluter refuses, one that expires).
--
-- Run from the driver root:
--   make test
-- or:
--   ./test/run_test.sh test_schluter_account_driver.lua

local T = require("testlib")

require("c4_shim")

-- The schluter account driver's write path against a scripted client: a
-- companion's write is sent but not echoed back to it (Schluter's POST answers
-- only {"Success":true}, so an echo would confirm the companion's pending write
-- before the cloud has), and a read a few seconds later hands over what the
-- cloud actually stored.
do
  local root = (debug.getinfo(1, "S").source:match("^@(.*[/\\])") or "./") .. ".."
  local DRIVER = root .. "/drivers/schluter/driver.lua"

  local deferred = require("deferred")
  -- Loaded before the stubs below, which would otherwise be redefined when the
  -- driver's requires first run these modules.
  require("drivers-common-public.global.lib")
  require("drivers-common-public.global.timer")

  local function resolved(value)
    local d = deferred.new()
    d:resolve(value)
    return d
  end

  local function copy(t)
    return JSON:decode(JSON:encode(t))
  end

  -- ─── Scripted Schluter client ──────────────────────────────────────────────

  local cloud = {
    SerialNumber = 1182342,
    Room = "Master Bathroom",
    RegulationMode = 1,
    SetPointTemp = 3111,
    ComfortTemperature = 2600,
    ManualTemperature = 2600,
    Temperature = 3130,
    Online = true,
  }
  local writes, reads = {}, 0
  local fake = {}
  function fake.isAuthenticated()
    return true
  end
  function fake.getThermostats()
    reads = reads + 1
    return resolved({ copy(cloud) })
  end
  function fake.setThermostat(_, serial, settings)
    writes[#writes + 1] = { serial = serial, settings = settings }
    return resolved(settings)
  end
  function fake.getNotification()
    return deferred.new()
  end
  function fake.cancelNotification() end
  package.loaded["schluter.client"] = {
    create = function()
      return fake
    end,
  }

  local timers = {}
  SetTimer = function(name, delay, callback, repeating)
    timers[name] = { delay = delay, callback = callback, repeating = repeating }
  end
  CancelTimer = function(name)
    timers[name] = nil
  end
  local function fire(name)
    local timer = timers[name]
    timers[name] = nil
    timer.callback()
  end

  local sends = {}
  C4.SendToProxy = function(_, idBinding, command, tParams)
    sends[#sends + 1] = { idBinding = idBinding, command = command, params = tParams }
  end
  local function handoffs()
    local list = {}
    for _, send in ipairs(sends) do
      if send.command == "updateThermostat" then
        list[#list + 1] = JSON:decode(send.params.JSON)
      end
    end
    return list
  end

  dofile(DRIVER)

  T.section("discovery hands the thermostat to its companion")
  EC.Refresh_Thermostats()
  local first = handoffs()[1]
  T.truthy("handed off", first)
  T.eq("as the cloud reports it", first and first.SetPointTemp, 3111)
  local bindingId
  for _, send in ipairs(sends) do
    if send.command == "updateThermostat" then
      bindingId = send.idBinding
    end
  end

  T.section("a companion's write is sent but not echoed")
  sends = {}
  local held = copy(cloud)
  held.RegulationMode = 2
  held.SetPointTemp = 2950
  held.ComfortTemperature = 2950
  RFP.setThermostat(bindingId, "setThermostat", { JSON = JSON:encode(held) })
  fire("SchluterWrite_1182342")
  T.eq("one write", #writes, 1)
  T.eq("with the companion's setpoint", writes[1] and writes[1].settings.SetPointTemp, 2950)
  T.eq("nothing is handed back", #handoffs(), 0)
  T.truthy("a read-back is scheduled", timers.SchluterReadback)
  T.eq("five seconds later", timers.SchluterReadback and timers.SchluterReadback.delay, 5 * 1000)

  T.section("a companion that binds before the read-back gets the cloud's state")
  OBC[bindingId](bindingId, "SCHLUTER_THERMOSTAT", true)
  local onBind = handoffs()[1]
  T.eq("not the unconfirmed write", onBind and onBind.SetPointTemp, 3111)
  sends = {}

  T.section("the read-back hands over what the cloud stored")
  -- Schluter has not applied it yet: the companion must see the old state, so its
  -- pending write stays pending and its retry re-sends.
  reads = 0
  fire("SchluterReadback")
  T.eq("the cloud is read", reads, 1)
  local stale = handoffs()[1]
  T.eq("a cloud still on the old setpoint is handed over as is", stale and stale.SetPointTemp, 3111)

  sends = {}
  cloud.RegulationMode, cloud.SetPointTemp, cloud.ComfortTemperature = 2, 2950, 2950
  EC.Refresh_Thermostats()
  local applied = handoffs()[1]
  T.eq("once applied, the new setpoint", applied and applied.SetPointTemp, 2950)
  T.eq("and hold", applied and applied.RegulationMode, 2)

  T.section("a read issued before the write is discarded")
  local pendingRead = deferred.new()
  fake.getThermostats = function()
    return pendingRead
  end
  EC.Refresh_Thermostats()
  fake.getThermostats = function()
    return resolved({ copy(cloud) })
  end
  RFP.setThermostat(bindingId, "setThermostat", { JSON = JSON:encode(held) })
  fire("SchluterWrite_1182342")
  sends = {}
  local before = copy(cloud)
  before.SetPointTemp = 2000
  pendingRead:resolve({ before })
  T.eq("its pre-write state never reaches the companion", #handoffs(), 0)
end

-- The schluter account driver against a Schluter that grants a session and then refuses it at once, every read
-- answering 401, as it did on 2026-11-11: the driver signs in again on a growing wait, not every few seconds. A
-- session that has worked and then expires is signed in again at once.
do
  local root = (debug.getinfo(1, "S").source:match("^@(.*[/\\])") or "./") .. ".."
  local DRIVER = root .. "/drivers/schluter/driver.lua"

  local deferred = require("deferred")
  -- Loaded before the stubs below, which would otherwise be redefined when the
  -- driver's requires first run these modules.
  require("drivers-common-public.global.lib")
  require("drivers-common-public.global.timer")

  local function resolved(value)
    local d = deferred.new()
    d:resolve(value)
    return d
  end

  local function rejected(value)
    local d = deferred.new()
    d:reject(value)
    return d
  end

  -- ─── Scripted Schluter client ──────────────────────────────────────────────

  local refusing = true
  local authed, signIns = false, 0
  local poll
  local fake = {}
  function fake.isAuthenticated()
    return authed
  end
  function fake.authenticate()
    signIns = signIns + 1
    authed = true
    return resolved(true)
  end
  function fake.logout()
    authed = false
  end
  function fake.getThermostats()
    if refusing then
      authed = false
      return rejected("HTTP 401")
    end
    return resolved({})
  end
  function fake.getNotification()
    if refusing then
      authed = false
      return rejected("HTTP 401")
    end
    poll = deferred.new()
    return poll
  end
  function fake.cancelNotification() end
  package.loaded["schluter.client"] = {
    create = function()
      return fake
    end,
  }

  local timers = {}
  SetTimer = function(name, delay, callback)
    timers[name] = { delay = delay, callback = callback }
  end
  CancelTimer = function(name)
    timers[name] = nil
  end
  local function fire(name)
    local timer = timers[name]
    timers[name] = nil
    timer.callback()
    return timer.delay
  end

  C4.UpdateProperty = function(_, name, value)
    Properties[name] = value
  end
  C4.GetDriverConfigInfo = function(_, key)
    return ({ minimum_os_version = "3.3.0", version = "20261111", model = "Schluter" })[key]
  end
  C4.GetVersionInfo = function()
    return { version = "4.3.0" }
  end
  C4.FireEventByID = function() end
  C4.SendToProxy = function() end

  --- Runs `path` as the open-source build compiles it: a line its directives leave out is blanked.
  local function dofileOss(path)
    local f = assert(io.open(path))
    local lines, stack, including = {}, {}, true
    for line in f:lines() do
      local ifdef, name = line:match("^%s*%-%-%s*#(ifn?def)%s+([%w_]+)%s*$")
      if ifdef then
        stack[#stack + 1] = including
        including = including and (name == "DRIVERCENTRAL") == (ifdef == "ifndef")
      elseif line:match("^%s*%-%-%s*#else%s*$") then
        including = stack[#stack] and not including
      elseif line:match("^%s*%-%-%s*#endif%s*$") then
        including = table.remove(stack)
      end
      lines[#lines + 1] = including and line or ""
    end
    f:close()
    assert(load(table.concat(lines, "\n"), "@" .. path))()
  end

  Properties = {
    ["Email"] = "owner@example.com",
    ["Password"] = "x",
    ["Log Level"] = "3 - Info",
    ["Log Mode"] = "Off",
    ["Automatic Updates"] = "Off",
  }
  dofileOss(DRIVER)
  OnDriverInit()
  OnDriverLateInit("DIT_STARTUP")

  T.section("a session refused at once is signed in again on a growing wait")
  -- Each sign-in's wait, in seconds, until ten minutes have gone by.
  local waits, statuses, elapsed = {}, {}, 0
  while elapsed < 600 do
    if timers.SchluterLogin then
      elapsed = elapsed + fire("SchluterLogin") / 1000
    elseif timers.SchluterLoginRetry then
      statuses[#statuses + 1] = Properties["Driver Status"]
      local wait = fire("SchluterLoginRetry") / 1000
      waits[#waits + 1] = wait
      elapsed = elapsed + wait
    elseif timers.SchluterNotify then
      elapsed = elapsed + fire("SchluterNotify") / 1000
    else
      break
    end
  end
  T.eq("seven sign-ins in ten minutes", signIns, 7)
  T.eq("each after a longer wait, up to five minutes", waits, { 5, 10, 20, 40, 80, 160, 300 })
  T.eq("Driver Status says when, first", statuses[1], "Not connected; retrying in 5s")
  T.eq("and last", statuses[#statuses], "Not connected; retrying in 300s")

  T.section("once a session works, an expired one is signed in again at once")
  refusing = false
  fire("SchluterLogin")
  T.eq("signed in", Properties["Login Status"], "Logged In")
  T.eq("and the long-poll is open", poll ~= nil, true)
  -- Schluter expires the session: the long-poll fails fast and the client drops it.
  authed = false
  signIns = 0
  poll:reject("HTTP 401")
  fire("SchluterNotify")
  T.eq("signed in again with no wait", timers.SchluterLoginRetry, nil)
  T.eq("the sign-in is on its way", timers.SchluterLogin ~= nil, true)
  fire("SchluterLogin")
  T.eq("one sign-in", signIns, 1)

  T.section("after a session that worked, a refused one waits from the bottom of the ladder")
  -- As on prod: the session worked, then Schluter starts refusing.
  refusing = true
  authed = false
  poll:reject("HTTP 401")
  fire("SchluterNotify")
  fire("SchluterLogin")
  T.eq("the refused session is not signed in again at once", timers.SchluterLogin, nil)
  T.eq(
    "it waits five seconds, not the five minutes the last refusal reached",
    timers.SchluterLoginRetry and timers.SchluterLoginRetry.delay,
    5000
  )
end

T.finish()
