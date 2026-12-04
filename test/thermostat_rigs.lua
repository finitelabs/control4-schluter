--- The schluter_thermostat conformance rigs: the driver as it ships, behind a fake of the account binding alone.
--- The fake is the Schluter cloud as the account relays it: a POST is applied a while after, the account reads
--- the thermostat back 5 seconds after each POST, and the cloud's notification of a change hands it over again.
--- One rig's cloud applies a write before the read-back, the other's only after it.

local Rig = require("thermostat_rig")
local Device = require("schluter.thermostat")
local constants = require("constants")

local ROOT = (debug.getinfo(1, "S").source:match("^@(.*)/") or ".") .. "/.."
local ACCOUNT = 5002
-- The account hands a thermostat over this soon after it binds, polls or reads back.
local ANSWER_MS = 50
-- The account reads a thermostat back this long after a POST.
local READBACK_MS = 5000

--- @class SchluterRigCloud
--- @field applyMs integer How long after a POST the cloud applies it.

--- @type SchluterRigCloud
local QUICK = { applyMs = 2000 }
--- @type SchluterRigCloud
local SLOW = { applyMs = 20000 }

--- A week of six events a day: weekdays in one group, the weekend in another.
--- @return table[]
local function week()
  local days = {}
  for day = 1, 7 do
    local group = day <= 5 and 1 or 2
    local events = {}
    for i, clock in ipairs({ "06:00:00", "08:00:00", "12:00:00", "13:00:00", "17:00:00", "22:00:00" }) do
      events[i] = { Clock = clock, ScheduleType = i - 1, TempFloor = i % 2 == 1 and 2800 or 2300, Active = true }
    end
    days[day] = { WeekDayGrpNo = group, Events = events }
  end
  return days
end

--- A fake Schluter cloud behind the driver's account binding.
--- @param h ThermostatRigHarness
--- @param cloud SchluterRigCloud
--- @param state ThermostatRigState
--- @return ThermostatRigDevice
local function device(h, cloud, state)
  local scheduled = Device.cToSchluter(state.heat or 21)
  local t = {
    SerialNumber = "1234",
    Online = true,
    Room = "Bathroom",
    Temperature = Device.cToSchluter(state.temperature or 22.5),
    SetPointTemp = scheduled,
    Heating = false,
    RegulationMode = Device.MODE.AUTO,
    ScheduleMode = Device.MODE.AUTO,
    MinTemp = 500,
    MaxTemp = 4000,
    TZOffset = "+00:00",
    Schedules = week(),
  }
  if state.hvacMode == "Off" then
    t.RegulationMode, t.SetPointTemp, t.ManualTemperature = Device.MODE.PERMANENT, t.MinTemp, t.MinTemp
  end
  local connected = true

  --- The account hands the thermostat over.
  local function handOff()
    if connected then
      ReceivedFromProxy(ACCOUNT, constants.CMD.UPDATE_THERMOSTAT, { JSON = JSON:encode(t) })
    end
  end

  --- The cloud derives the setpoint from the mode.
  local function regulate()
    local mode = Device.currentMode(t)
    if mode == Device.MODE.AUTO then
      t.SetPointTemp = scheduled
    elseif mode == Device.MODE.UNTIL then
      t.SetPointTemp = t.ComfortTemperature
    else
      t.SetPointTemp = t.ManualTemperature
    end
    t.Heating = t.SetPointTemp > t.Temperature
  end

  --- @param settings table
  local function post(settings)
    h.clock.at(cloud.applyMs, function()
      for _, k in ipairs({ "RegulationMode", "ManualTemperature", "ComfortTemperature", "ComfortEndTime", "Schedules" }) do
        if settings[k] ~= nil then
          t[k] = settings[k]
        end
      end
      t.ScheduleMode = t.RegulationMode
      regulate()
      handOff()
    end)
    h.clock.at(READBACK_MS, handOff)
  end

  local prior = C4.SendToProxy
  C4.SendToProxy = function(self, id, cmd, params, ...)
    if tonumber(id) == ACCOUNT then
      if connected and cmd == constants.CMD.SET_THERMOSTAT then
        post(JSON:decode(params.JSON))
      end
      return
    end
    return prior(self, id, cmd, params, ...)
  end

  h.clock.at(ANSWER_MS, handOff)

  --- @type ThermostatRigDevice
  local fake = {}

  function fake.state()
    local off = Device.isOff(t)
    return {
      temperature = Device.schluterToC(t.Temperature),
      heat = Device.schluterToC(t.SetPointTemp),
      hvacMode = off and "Off" or "Heat",
      holdMode = not off and Device.MODE_TO_HOLD[Device.currentMode(t)] or "Off",
    }
  end

  function fake.set(change)
    if change.temperature then
      t.Temperature = Device.cToSchluter(change.temperature)
    end
    if change.hvacMode then
      Device.applyHvacMode(t, change.hvacMode)
    end
    if change.heat then
      t.ComfortTemperature = Device.cToSchluter(change.heat)
      t.RegulationMode, t.ScheduleMode = Device.MODE.UNTIL, Device.MODE.UNTIL
    end
    regulate()
    h.clock.at(ANSWER_MS, handOff)
  end

  function fake.drop()
    connected = false
    ReceivedFromProxy(ACCOUNT, constants.CMD.GO_OFFLINE, {})
  end

  function fake.back()
    connected = true
    h.clock.at(ANSWER_MS, handOff)
  end

  return fake
end

--- A rig for one cloud. OnDriverInit is not called: its --#ifdef DRIVERCENTRAL arms are plain comments in
--- unpreprocessed source, so both would run and need the cloud client.
--- @param name string
--- @param cloud SchluterRigCloud
--- @return ThermostatRig
local function rig(name, cloud)
  --- @type ThermostatRig
  local r = { name = name, settleMs = math.max(cloud.applyMs, READBACK_MS) + 1000 }
  function r.load(h, state)
    local fake = device(h, cloud, state or {})
    dofile(ROOT .. "/drivers/schluter_thermostat/driver.lua")
    ShimLateInit()
    return fake
  end
  return r
end

return {
  version = Rig.VERSION,
  rigs = {
    schluter_thermostat = {
      rig("a cloud that applies a write before the read-back", QUICK),
      rig("a cloud that applies a write after the read-back", SLOW),
    },
  },
}
