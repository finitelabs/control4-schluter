--- The Schluter thermostat object: reading it and writing the settings POSTed back to the Schluter cloud.
---
--- Pure logic, with no C4 side effects. See docs/schluter-api-reference.md.

require("lib.utils") -- tofinite

local M = {}

--- Schluter wire temperatures are Celsius × 100 (hundredths of a degree C).
local SCHLUTER_SCALE = 100
--- ScheduleMode enum used by the Schluter API.
M.MODE = { AUTO = 1, UNTIL = 2, PERMANENT = 3 }
--- The minimum of a device that reports no MinTemp: 5.00 °C. Off is a permanent hold at the minimum.
M.MIN_TEMP = 500
--- Setpoint bounds of a device that reports none: 5–70 °C.
M.MIN_C, M.MAX_C = 5, 70

-- ─── Temperature conversion ────────────────────────────────────────────────

--- @param n number Schluter wire value (°C × 100)
--- @return number|nil celsius
function M.schluterToC(n)
  local v = tofinite(n)
  if v == nil then
    return nil
  end
  return v / SCHLUTER_SCALE
end

--- @param c number Celsius
--- @return integer schluter wire value (°C × 100, rounded)
function M.cToSchluter(c)
  return math.floor(tonumber(c) * SCHLUTER_SCALE + 0.5)
end

-- ─── Reading the device object ─────────────────────────────────────────────

--- The device's current regulation mode. Schluter uses `RegulationMode`; NuHeat
--- uses `ScheduleMode` (same 1/2/3 enum). Read whichever is present.
--- @param settings table
--- @return integer|nil
function M.currentMode(settings)
  return tonumber(settings.RegulationMode or settings.ScheduleMode)
end

--- Whether the thermostat is off: a permanent hold at its minimum.
--- @param settings table
--- @return boolean
function M.isOff(settings)
  return M.currentMode(settings) == M.MODE.PERMANENT
    and tonumber(settings.SetPointTemp) == (tonumber(settings.MinTemp) or M.MIN_TEMP)
end

--- The device's setpoint range in Celsius.
--- @param settings table
--- @return ThermostatRange
function M.range(settings)
  return {
    min = M.schluterToC(settings.MinTemp) or M.MIN_C,
    max = M.schluterToC(settings.MaxTemp) or M.MAX_C,
  }
end

-- ─── Settings builders (Control4 → Schluter POST body) ───────────────────────

--- Set the regulation mode on both fields so either backend honors it. Schluter
--- reads `RegulationMode` (setting only `ScheduleMode` is silently ignored, so
--- the device keeps following its schedule and the setpoint never holds).
--- @param settings table
--- @param mode integer
local function setMode(settings, mode)
  settings.RegulationMode = mode
  settings.ScheduleMode = mode
end

--- Write the held setpoint onto the field the given mode actually reads: Manual
--- (permanent) regulates to ManualTemperature, Comfort (temporary) regulates to
--- ComfortTemperature. SetPointTemp is set too (it mirrors the active setpoint).
--- @param settings table
--- @param schluter number setpoint in Schluter units (°C×100)
--- @param mode integer
local function setHeldTemp(settings, schluter, mode)
  settings.SetPointTemp = schluter
  if mode == M.MODE.PERMANENT then
    settings.ManualTemperature = schluter
  elseif mode == M.MODE.UNTIL then
    settings.ComfortTemperature = schluter
  end
end

--- Set the heat setpoint (°C). Enters a temporary Comfort hold until the next
--- scheduled change, unless the thermostat is already in a permanent (Manual)
--- hold — in which case the permanent hold is kept at the new temperature.
--- @param settings table Current Schluter settings object (mutated + returned).
--- @param celsius number
--- @param comfortEndTime string|nil Schluter datetime for the Comfort hold end.
--- @return table settings
function M.applySetpoint(settings, celsius, comfortEndTime)
  local schluter = M.cToSchluter(celsius)
  local mode = M.currentMode(settings) == M.MODE.PERMANENT and M.MODE.PERMANENT or M.MODE.UNTIL
  setHeldTemp(settings, schluter, mode)
  if mode == M.MODE.UNTIL and comfortEndTime then
    settings.ComfortEndTime = comfortEndTime
  end
  setMode(settings, mode)
  return settings
end

--- Control4 hold mode -> regulation mode. "Off" resumes the schedule (Auto);
--- "Until Next" is a temporary Comfort hold; "Permanent" is a Manual hold.
M.HOLD_TO_MODE = {
  ["Off"] = M.MODE.AUTO,
  ["Until Next"] = M.MODE.UNTIL,
  ["Permanent"] = M.MODE.PERMANENT,
}

--- Regulation mode -> Control4 hold mode.
M.MODE_TO_HOLD = {
  [M.MODE.AUTO] = "Off",
  [M.MODE.UNTIL] = "Until Next",
  [M.MODE.PERMANENT] = "Permanent",
}

--- Apply a Control4 hold-mode change to the device, holding the current setpoint on
--- the field the target mode reads.
--- @param settings table
--- @param holdMode string
--- @param comfortEndTime string|nil Schluter datetime for a Comfort hold end.
--- @return table settings
function M.applyHold(settings, holdMode, comfortEndTime)
  local mode = M.HOLD_TO_MODE[holdMode]
  if mode then
    if mode ~= M.MODE.AUTO then
      setHeldTemp(settings, tonumber(settings.SetPointTemp), mode)
      if mode == M.MODE.UNTIL and comfortEndTime then
        settings.ComfortEndTime = comfortEndTime
      end
    end
    setMode(settings, mode)
  end
  return settings
end

--- Set the HVAC mode. "Heat" resumes the schedule (Auto); "Off" is a permanent hold
--- at the device minimum.
--- @param settings table
--- @param mode string "Heat" | "Off"
--- @return table settings
function M.applyHvacMode(settings, mode)
  if mode == "Off" then
    -- Manual mode regulates to ManualTemperature and recomputes SetPointTemp from
    -- it, so both must be written or the setpoint springs back and Off is lost.
    setHeldTemp(settings, tonumber(settings.MinTemp) or M.MIN_TEMP, M.MODE.PERMANENT)
    setMode(settings, M.MODE.PERMANENT)
  else
    setMode(settings, M.MODE.AUTO)
  end
  return settings
end

--- Parse a Schluter TZ offset ("±HH:MM") into seconds east of UTC.
--- @param tz string|nil
--- @return integer
function M.tzOffsetSeconds(tz)
  local sign, h, m = tostring(tz):match("([%+%-])(%d+):(%d+)")
  if not sign then
    return 0
  end
  local secs = tonumber(h) * 3600 + tonumber(m) * 60
  return sign == "-" and -secs or secs
end

--- Next enabled schedule event as a Schluter UTC datetime string
--- ("dd/MM/yyyy HH:MM:SS +00:00"), for a Comfort hold's ComfortEndTime ("until
--- the next scheduled change"). Returns nil if there is no schedule.
--- @param device table
--- @param nowUtc integer current UTC epoch (os.time())
--- @param tzOffsetSec integer device offset east of UTC, seconds
--- @return string|nil
function M.nextEventEndTime(device, nowUtc, tzOffsetSec)
  local schedules = (device or {}).Schedules
  if type(schedules) ~= "table" then
    return nil
  end
  -- Read (nowUtc + offset) as if UTC to get the device's local wall clock.
  local localEpoch = nowUtc + tzOffsetSec
  local lt = os.date("!*t", localEpoch)
  local nowMin = lt.hour * 60 + lt.min
  local midnightLocal = localEpoch - nowMin * 60 - lt.sec
  -- Lua wday 1=Sun..7=Sat -> Schluter schedule index 1=Mon..7=Sun.
  local luaToSchluter = { [1] = 7, [2] = 1, [3] = 2, [4] = 3, [5] = 4, [6] = 5, [7] = 6 }
  for dayAhead = 0, 7 do
    local wday = ((lt.wday - 1 + dayAhead) % 7) + 1
    local sched = schedules[luaToSchluter[wday]]
    if sched and type(sched.Events) == "table" then
      for _, event in ipairs(sched.Events) do
        local em = M.clockToMinutes(event.Clock)
        if event.Active == true and (dayAhead > 0 or em > nowMin) then
          local eventUtc = midnightLocal + dayAhead * 86400 + em * 60 - tzOffsetSec
          return os.date("!%d/%m/%Y %H:%M:%S +00:00", eventUtc)
        end
      end
    end
  end
  return nil
end

-- ─── Schedule model (Control4 thermostatV2 ⇄ Schluter Schedules[]) ────────────
--
-- Schluter `device.Schedules` is a 7-element array indexed by Schluter day
-- (1=Mon .. 7=Sun). Each entry = `{ WeekDayGrpNo, Events[1..6] }`, each event =
-- `{ Clock "HH:MM:SS", ScheduleType, TempFloor (°C×100), Active }`. Days sharing
-- a `WeekDayGrpNo` share one program, so editing one propagates to the whole
-- group, matching the Schluter thermostat's own grouping behavior. Control4's
-- schedule is per-day (day 0=Sun .. 6=Sat) with entry index 0..5, mapped 1:1 to
-- the device's 6 events. Heat-only.

--- Schluter schedule array index (1=Mon..7=Sun) -> C4 day (0=Sun..6=Sat).
M.SCHLUTER_TO_C4_DAY = { 1, 2, 3, 4, 5, 6, 0 }
--- C4 day (0=Sun..6=Sat) -> Schluter schedule array index (1=Mon..7=Sun).
M.C4_TO_SCHLUTER_DAY = { [0] = 7, [1] = 1, [2] = 2, [3] = 3, [4] = 4, [5] = 5, [6] = 6 }

--- Parse "HH:MM:SS" (or "HH:MM") into minutes since midnight.
--- @param clock string
--- @return integer minutes
function M.clockToMinutes(clock)
  local h, m = tostring(clock):match("(%d+):(%d+)")
  if not h then
    return 0
  end
  return tonumber(h) * 60 + tonumber(m)
end

--- The latest clock an event may have: 27:00, three hours into the next day.
M.LAST_CLOCK_MINUTES = 27 * 60

--- Format minutes since midnight as "HH:MM:SS". Up to LAST_CLOCK_MINUTES the hour runs past 23, for an event the
--- next morning; beyond it the time wraps into the day.
--- @param minutes number
--- @return string
function M.minutesToClock(minutes)
  local mins = math.floor(tonumber(minutes) or 0)
  if mins < 0 or mins > M.LAST_CLOCK_MINUTES then
    mins = mins % 1440
  end
  return string.format("%02d:%02d:00", math.floor(mins / 60), mins % 60)
end

--- The device's schedule as Control4 entries. An event with no readable setpoint
--- is left out; the rest of the week is kept.
--- @param device table Schluter thermostat object
--- @return ThermostatEntry[] entries
--- @return integer skipped
function M.scheduleEntries(device)
  local entries, skipped = {}, 0
  local schedules = (device or {}).Schedules
  if type(schedules) ~= "table" then
    return entries, skipped
  end
  for schluterDay, schedule in ipairs(schedules) do
    local day = M.SCHLUTER_TO_C4_DAY[schluterDay]
    if day ~= nil and type(schedule) == "table" and type(schedule.Events) == "table" then
      for index, event in ipairs(schedule.Events) do
        local heat = M.schluterToC(event.TempFloor)
        if heat == nil then
          skipped = skipped + 1
        else
          entries[#entries + 1] = {
            day = day,
            index = index - 1,
            -- An event past midnight (up to 27:00) shows at its time the next morning.
            minutes = M.clockToMinutes(event.Clock) % 1440,
            enabled = event.Active == true,
            heat = heat,
          }
        end
      end
    end
  end
  return entries, skipped
end

--- Whether two schedules hold the same events.
--- @param a table|nil Schedules
--- @param b table|nil Schedules
--- @return boolean
function M.sameSchedule(a, b)
  if type(a) ~= "table" or type(b) ~= "table" or #a ~= #b then
    return a == b
  end
  for i, day in ipairs(a) do
    local x, y = day.Events or {}, b[i].Events or {}
    if #x ~= #y then
      return false
    end
    for j, e in ipairs(x) do
      local f = y[j]
      if
        M.clockToMinutes(e.Clock) ~= M.clockToMinutes(f.Clock)
        or (e.Active == true) ~= (f.Active == true)
        or tonumber(e.TempFloor) ~= tonumber(f.TempFloor)
      then
        return false
      end
    end
  end
  return true
end

--- Apply one Control4 schedule entry to the device, propagating to every day
--- sharing the edited day's WeekDayGrpNo. Mutates `device.Schedules` in place and
--- preserves each event's existing ScheduleType.
--- @param device table
--- @param entry ThermostatEntry
function M.applyScheduleEntry(device, entry)
  local schedules = (device or {}).Schedules
  local schluterDay = M.C4_TO_SCHLUTER_DAY[entry.day]
  if type(schedules) ~= "table" or not schluterDay or type(schedules[schluterDay]) ~= "table" then
    return
  end
  local group = schedules[schluterDay].WeekDayGrpNo
  for _, schedule in ipairs(schedules) do
    if schedule.WeekDayGrpNo == group and type(schedule.Events) == "table" then
      local event = schedule.Events[entry.index + 1]
      if event then
        local minutes = entry.minutes
        -- An event past midnight is shown at its time the next morning, and keeps that day when it stays in reach.
        if M.clockToMinutes(event.Clock) >= 1440 and minutes + 1440 <= M.LAST_CLOCK_MINUTES then
          minutes = minutes + 1440
        end
        event.Clock = M.minutesToClock(minutes)
        if entry.heat ~= nil then
          event.TempFloor = M.cToSchluter(entry.heat)
        end
        event.Active = entry.enabled == true
      end
    end
  end
end

--- Re-sort every day's events by clock (ascending) and renumber each event's
--- ScheduleType to its new position (0-based). The device stores the six daily
--- events in time order with ScheduleType == index, and an edit that moves an
--- event past a neighbor needs this to keep that order. Mutates `device.Schedules`
--- in place. A device with FixedPeriods keeps each event where it is.
--- @param device table
function M.normalizeSchedule(device)
  local schedules = (device or {}).Schedules
  if type(schedules) ~= "table" or device.FixedPeriods then
    return
  end
  for _, schedule in ipairs(schedules) do
    if type(schedule.Events) == "table" then
      table.sort(schedule.Events, function(a, b)
        return M.clockToMinutes(a.Clock) < M.clockToMinutes(b.Clock)
      end)
      for i, event in ipairs(schedule.Events) do
        event.ScheduleType = i - 1
      end
    end
  end
end

return M
