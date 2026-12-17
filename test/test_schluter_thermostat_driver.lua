-- Tests for drivers/schluter_thermostat/driver.lua as a Schluter adapter: the account's handoff shown as the
-- thermostat's state and weekly schedule, each command written as the settings object the account POSTs, a write
-- built on the one before it while the cloud catches up, and the thermostat offline. The conformance run covers
-- what the thermostat library does with the proxy.
--
-- Run from the driver root:
--   make test
-- or:
--   ./test/run_test.sh test_schluter_thermostat_driver.lua

local T = require("testlib")
require("c4_shim")
local F = require("c4_fixtures")
local constants = require("constants")

local root = F.repoRoot()
local xml = assert(io.open(root .. "/drivers/schluter_thermostat/driver.xml")):read("*a")
F.seedProperties(xml)
F.answerConfig(xml)

local clock = F.virtualClock()

local PROXY, ACCOUNT = 5001, 5002

local proxied = {}
function C4:SendToProxy(idBinding, command, params)
  proxied[#proxied + 1] = { id = idBinding, command = command, params = params or {} }
end
local function last(id, command)
  for i = #proxied, 1, -1 do
    if proxied[i].id == id and proxied[i].command == command then
      return proxied[i].params
    end
  end
end
local function count(id, command)
  local n = 0
  for _, p in ipairs(proxied) do
    if p.id == id and p.command == command then
      n = n + 1
    end
  end
  return n
end
--- The settings last written to the account.
local function written()
  local params = last(ACCOUNT, constants.CMD.SET_THERMOSTAT)
  return params and JSON:decode(params.JSON)
end

local updates = {}
function C4:UpdateProperty(name, value)
  updates[name] = value
  Properties[name] = value
end

local warnings, errors = {}, {}
local log = require("lib.logging")
local logWarn, logError = log.warn, log.error
function log.warn(self, fmt, ...)
  warnings[#warnings + 1] = string.format(tostring(fmt), ...)
  return logWarn(self, fmt, ...)
end
function log.error(self, fmt, ...)
  errors[#errors + 1] = string.format(tostring(fmt), ...)
  return logError(self, fmt, ...)
end

--- A week of six events a day: weekdays in one group, the weekend in another.
local function week()
  local days = {}
  for day = 1, 7 do
    local events = {}
    for i, clockText in ipairs({ "06:00:00", "08:00:00", "12:00:00", "13:00:00", "17:00:00", "22:00:00" }) do
      events[i] = { Clock = clockText, ScheduleType = i - 1, TempFloor = 2000 + i * 50, Active = i ~= 3 }
    end
    days[day] = { WeekDayGrpNo = day <= 5 and 1 or 2, Events = events }
  end
  return days
end

local function thermostat(over)
  local t = {
    SerialNumber = "1234",
    Online = true,
    Temperature = 2150,
    SetPointTemp = 2200,
    Heating = true,
    RegulationMode = 1,
    MinTemp = 500,
    MaxTemp = 4000,
    TZOffset = "+00:00",
    Schedules = week(),
  }
  for k, v in pairs(over or {}) do
    t[k] = v
  end
  return t
end

local function handOver(t)
  ReceivedFromProxy(ACCOUNT, constants.CMD.UPDATE_THERMOSTAT, { JSON = JSON:encode(t) })
end

local ok, err = T.capture(function()
  F.dofileBuild(root .. "/drivers/schluter_thermostat/driver.lua", "oss")
  OnDriverInit()
  ShimLateInit()
end)
T.truthy("loads and starts", ok, err)
T.eq("waits for the account", updates["Driver Status"], "Waiting for thermostat")
ReceivedFromProxy(PROXY, "SET_SCALE", { SCALE = "CELSIUS" })

T.section("the account's handoff")
proxied = {}
handOver({ Thermostat = thermostat() })
T.eq("reads a handoff wrapped in Thermostat", updates["Driver Status"], "Online")
T.eq("the serial number", updates["Serial ID"], "1234")
T.eq("connects the thermostat", last(PROXY, "CONNECTION"), { CONNECTED = "true" })
T.eq("the floor temperature", last(PROXY, "TEMPERATURE_CHANGED").TEMPERATURE, "21.5")
T.eq("the setpoint", last(PROXY, "HEAT_SETPOINT_CHANGED").SETPOINT, "22")
T.eq("heating", last(PROXY, "HVAC_STATE_CHANGED").STATE, "Heat")
T.eq("following the schedule", last(PROXY, "HOLD_MODE_CHANGED").MODE, "Off")
T.eq("in Heat", last(PROXY, "HVAC_MODE_CHANGED").MODE, "Heat")
T.eq("every schedule entry", count(PROXY, "SCHEDULE_ENTRY_CHANGED"), 42)
local monday = nil
for _, p in ipairs(proxied) do
  if p.command == "SCHEDULE_ENTRY_CHANGED" and p.params.DayIndex == "1" and p.params.EntryIndex == "2" then
    monday = p.params
  end
end
T.eq("Monday's third event as the editor shows it", monday and monday.TimeMinutes, "720")
T.eq("disabled where the device's is", monday and monday.EnabledFlag, "false")

handOver(thermostat({ RegulationMode = 2 }))
T.eq("a Comfort hold is Until Next", last(PROXY, "HOLD_MODE_CHANGED").MODE, "Until Next")
handOver(thermostat({ RegulationMode = 3 }))
T.eq("a Manual hold is Permanent", last(PROXY, "HOLD_MODE_CHANGED").MODE, "Permanent")
handOver(thermostat({ RegulationMode = 3, SetPointTemp = 500 }))
T.eq("a Manual hold at the minimum is Off", last(PROXY, "HVAC_MODE_CHANGED").MODE, "Off")
T.eq("with no hold", last(PROXY, "HOLD_MODE_CHANGED").MODE, "Off")
handOver(thermostat({ RegulationMode = 3, SetPointTemp = 500, MinTemp = 700 }))
T.eq("the minimum is the device's own", last(PROXY, "HVAC_MODE_CHANGED").MODE, "Heat")
handOver(thermostat({ RegulationMode = 3, SetPointTemp = 700, MinTemp = 700 }))
T.eq("Off at a minimum of 7 °C", last(PROXY, "HVAC_MODE_CHANGED").MODE, "Off")
handOver(thermostat({ MinTemp = 700, MaxTemp = 3500 }))
local caps = last(PROXY, "DYNAMIC_CAPABILITIES_CHANGED") or {}
T.eq("its setpoint range", { caps.HEAT_SETPOINT_MIN_C, caps.HEAT_SETPOINT_MAX_C }, { "7", "35" })

T.section("a schedule event the device gives no setpoint for")
local holed = thermostat()
holed.Schedules[2].Events[4].TempFloor = nil
holed.Schedules[3].Events[1].TempFloor = "warm"
holed.Schedules[4].Events[6].Clock = "25:00:00"
proxied, warnings, errors = {}, {}, {}
handOver(holed)
T.eq("is left out, and the rest of the week kept as it was", count(PROXY, "SCHEDULE_ENTRY_CHANGED"), 1)
local warned = false
for _, w in ipairs(warnings) do
  warned = warned or w:match("Skipping 2 schedule entries") ~= nil
end
T.truthy("with a warning", warned)
T.eq("and no error", errors, {})
T.eq(
  "an event past midnight shows at its time the next morning",
  last(PROXY, "SCHEDULE_ENTRY_CHANGED").TimeMinutes,
  "60"
)

T.section("each command, as the settings the account writes")
handOver(thermostat())
clock.run(61 * 1000)
proxied = {}
ReceivedFromProxy(PROXY, "SET_SETPOINT_HEAT", { CELSIUS = "24.5" })
local w = written() or {}
T.eq("a setpoint holds until the next event", w.RegulationMode, 2)
T.eq("on both mode fields", w.ScheduleMode, 2)
T.eq("at the setpoint", { w.ComfortTemperature, w.SetPointTemp }, { 2450, 2450 })
T.truthy("ending at the next event", type(w.ComfortEndTime) == "string" and w.ComfortEndTime:match("%+00:00$"))
handOver(thermostat({ RegulationMode = 2, SetPointTemp = 2450, ComfortTemperature = 2450 }))

handOver(thermostat({ RegulationMode = 3, ManualTemperature = 2200 }))
proxied = {}
ReceivedFromProxy(PROXY, "SET_SETPOINT_HEAT", { CELSIUS = "23" })
w = written() or {}
T.eq("a setpoint in a permanent hold keeps it", { w.RegulationMode, w.ManualTemperature }, { 3, 2300 })
handOver(thermostat({ RegulationMode = 3, SetPointTemp = 2300, ManualTemperature = 2300 }))

proxied = {}
ReceivedFromProxy(PROXY, "SET_MODE_HOLD", { MODE = "Off" })
T.eq("hold Off follows the schedule", (written() or {}).RegulationMode, 1)
handOver(thermostat())
proxied = {}
ReceivedFromProxy(PROXY, "SET_MODE_HOLD", { MODE = "Permanent" })
w = written() or {}
T.eq("hold Permanent holds the setpoint", { w.RegulationMode, w.ManualTemperature }, { 3, 2200 })
handOver(thermostat({ RegulationMode = 3, ManualTemperature = 2200 }))

proxied = {}
ReceivedFromProxy(PROXY, "SET_MODE_HVAC", { MODE = "Off" })
w = written() or {}
T.eq("Off is a permanent hold at the minimum", { w.RegulationMode, w.ManualTemperature, w.SetPointTemp }, {
  3,
  500,
  500,
})
handOver(thermostat({ RegulationMode = 3, SetPointTemp = 500, ManualTemperature = 500 }))
proxied = {}
ReceivedFromProxy(PROXY, "SET_MODE_HVAC", { MODE = "Heat" })
T.eq("Heat follows the schedule", (written() or {}).RegulationMode, 1)
handOver(thermostat())

T.section("a schedule edit")
proxied = {}
-- Monday's second event to 07:00 and 21.5 °C, sent in tenths of a kelvin.
ReceivedFromProxy(PROXY, "UPDATE_SCHEDULE_ENTRIES", {
  DAY_INDEX = "1",
  ENTRY_INDEX = "1",
  ENTRY_TIME = "420",
  ENABLED = "true",
  HEAT_SETPOINT = "2946.5",
})
w = written() or {}
local events = w.Schedules and w.Schedules[3].Events[2] or {}
T.eq("reaches every day of its group", { events.Clock, events.TempFloor }, { "07:00:00", 2150 })
T.eq("and no day outside it", w.Schedules and w.Schedules[6].Events[2].TempFloor, 2100)
handOver(w)
proxied = {}
ReceivedFromProxy(PROXY, "UPDATE_SCHEDULE_ENTRIES", {
  DAY_INDEX = "1",
  ENTRY_INDEX = "1",
  ENTRY_TIME = "420",
  ENABLED = "true",
  HEAT_SETPOINT = "2951.5",
})
T.eq("re-saving 21.5 °C as the editor's 22 °C writes nothing", written(), nil)
ReceivedFromProxy(PROXY, "UPDATE_SCHEDULE_ENTRIES", {
  DAY_INDEX = "1",
  ENTRY_INDEX = "0",
  ENTRY_TIME = "600",
  ENABLED = "true",
  HEAT_SETPOINT = "2951.5",
})
w = written() or {}
local day = w.Schedules and w.Schedules[1].Events or {}
T.eq(
  "an event moved past a neighbor is written in time order",
  { day[1] and day[1].Clock, day[2] and day[2].Clock, day[2] and day[2].ScheduleType },
  { "07:00:00", "10:00:00", 1 }
)
handOver(w)
clock.run(61 * 1000)

T.section("an event past midnight")
local late = thermostat()
for _, d in ipairs(late.Schedules) do
  d.Events[6].Clock = "25:00:00"
end
handOver(late)
proxied = {}
-- Shown at 01:00 the next morning; only its setpoint changes.
ReceivedFromProxy(PROXY, "UPDATE_SCHEDULE_ENTRIES", {
  DAY_INDEX = "1",
  ENTRY_INDEX = "5",
  ENTRY_TIME = "60",
  ENABLED = "true",
  HEAT_SETPOINT = "2971.5",
})
w = written() or {}
local kept = {}
for _, d in ipairs(w.Schedules or {}) do
  if d.WeekDayGrpNo == 1 then
    kept[#kept + 1] = d.Events[6].Clock .. " " .. tostring(d.Events[6].TempFloor)
  end
end
T.eq("keeps its next-morning clock and its place", kept, {
  "25:00:00 2400",
  "25:00:00 2400",
  "25:00:00 2400",
  "25:00:00 2400",
  "25:00:00 2400",
})
handOver(late)
proxied = {}
ReceivedFromProxy(PROXY, "UPDATE_SCHEDULE_ENTRIES", {
  DAY_INDEX = "1",
  ENTRY_INDEX = "5",
  ENTRY_TIME = "240",
  ENABLED = "true",
  HEAT_SETPOINT = "2961.5",
})
w = written() or {}
local first
for _, d in ipairs(w.Schedules or {}) do
  if d.WeekDayGrpNo == 1 then
    first = d.Events[1].Clock
    break
  end
end
T.eq("moved beyond 27:00, it becomes that day's 04:00", first, "04:00:00")
handOver(thermostat())
clock.run(61 * 1000)

T.section("a write while the cloud has not shown the one before")
handOver(thermostat())
proxied = {}
ReceivedFromProxy(PROXY, "SET_MODE_HOLD", { MODE = "Permanent" })
handOver(thermostat())
ReceivedFromProxy(PROXY, "UPDATE_SCHEDULE_ENTRIES", {
  DAY_INDEX = "6",
  ENTRY_INDEX = "0",
  ENTRY_TIME = "480",
  ENABLED = "true",
  HEAT_SETPOINT = "2951.5",
})
w = written() or {}
T.eq("keeps the hold it has not shown", w.RegulationMode, 3)
T.eq("and carries the edit", w.Schedules and w.Schedules[6].Events[1].Clock, "08:00:00")
handOver(w)
handOver(thermostat())
proxied = {}
ReceivedFromProxy(PROXY, "SET_MODE_HOLD", { MODE = "Until Next" })
w = written() or {}
T.eq("once shown, the next builds on the device's", w.Schedules and w.Schedules[6].Events[1].Clock, "06:00:00")
handOver(thermostat({ RegulationMode = 2, ComfortTemperature = 2200 }))
proxied = {}
ReceivedFromProxy(PROXY, "SET_MODE_HOLD", { MODE = "Permanent" })
clock.run(120 * 1000)
handOver(thermostat())
proxied = {}
ReceivedFromProxy(PROXY, "SET_SETPOINT_HEAT", { CELSIUS = "26" })
T.eq("and once it has gone unshown too long", (written() or {}).RegulationMode, 2)

T.section("offline")
handOver(thermostat())
proxied = {}
handOver(thermostat({ Online = false }))
T.eq("a thermostat the cloud says is offline", last(PROXY, "CONNECTION"), { CONNECTED = "false" })
T.eq("shows as Offline", updates["Driver Status"], "Offline")
proxied = {}
ReceivedFromProxy(PROXY, "SET_SETPOINT_HEAT", { CELSIUS = "25" })
T.eq("takes no command", written(), nil)
handOver(thermostat())
T.eq("and is back with its next handoff", last(PROXY, "CONNECTION"), { CONNECTED = "true" })
proxied = {}
ReceivedFromProxy(ACCOUNT, constants.CMD.GO_OFFLINE, {})
T.eq("the account's goOffline", last(PROXY, "CONNECTION"), { CONNECTED = "false" })
T.eq("clears the serial number", updates["Serial ID"], "")
T.eq("shows as Offline too", updates["Driver Status"], "Offline")

T.section("another thermostat bound")
handOver(thermostat())
ReceivedFromProxy(PROXY, "SET_MODE_HOLD", { MODE = "Permanent" })
proxied = {}
local other = thermostat({ SerialNumber = "5678", Schedules = {} })
other.Temperature = nil
handOver(other)
T.eq("shows its serial number", updates["Serial ID"], "5678")
T.eq("connects", last(PROXY, "CONNECTION"), { CONNECTED = "true" })
T.eq("with no temperature until it gives one", last(PROXY, "TEMPERATURE_CHANGED"), nil)
ReceivedFromProxy(PROXY, "SET_SETPOINT_HEAT", { CELSIUS = "24" })
w = written() or {}
T.eq("a write right after goes out on its own settings", w.SerialNumber, "5678")
T.eq("not on the last one's write", w.RegulationMode, 2)

T.eq("no callback raised", clock.errors, {})
clock.restore()

T.section("Show Only in This Room keeps the thermostat to the room it is in")
do
  local kept = 0
  local keepOnlyInThisRoom = KeepOnlyInThisRoom
  KeepOnlyInThisRoom = function()
    kept = kept + 1
  end
  EC.Show_Only_in_This_Room()
  KeepOnlyInThisRoom = keepOnlyInThisRoom
  T.eq("the action runs it once", kept, 1)
end

T.finish()
