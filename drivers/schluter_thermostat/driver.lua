-- Schluter DITRA-HEAT thermostat companion driver.
--
-- Presents one Schluter (OJ Microline) floor-heating thermostat as a C4
-- thermostat. It owns no cloud session: the account driver polls the Schluter
-- cloud and hands the raw thermostat object down over the account binding
-- (RFP.updateThermostat / RFP.goOffline); writes go back up as SET_THERMOSTAT
-- commands for the account to POST.

require("lib.utils")
require("drivers-common-public.global.handlers")
require("drivers-common-public.global.lib")
require("drivers-common-public.global.timer")

JSON = require("JSON")

local log = require("lib.logging")
local values = require("lib.values")
local Thermostat = require("lib.thermostat")
local Device = require("schluter.thermostat")
local constants = require("constants")
--#ifdef DRIVERCENTRAL
local drivercentral = require("lib.drivercentral")
local updateSettings = require("lib.update-settings")
local supportCode = require("lib.support-code")
local diagnostics = require("lib.diagnostics")
--#endif

--- Consumer connection bound up to the Schluter account driver.
local ACCOUNT_BINDING = 5002
--- Temperature value output connection.
local TEMP_OUTPUT_BINDING = 5010

--- How long a write is shown and built on before a handoff that disagrees is taken. The Schluter cloud can
--- take tens of seconds to apply a change, leaving a hold slowest, and now and then drops one.
local CONFIRM_MS = 60 * 1000
--- Resend an unconfirmed write this often, so a dropped one still takes.
local RETRY_MS = 12 * 1000

--- Set true at the end of OnDriverLateInit, after the boot-time property replay;
--- OPC.Driver_Status re-pins "Initializing" until then.
local gInitialized = false
--- The last thermostat object the account handed over. `nil` until the first handoff.
--- @type table|nil
local gDevice = nil
--- The serial number last handed over, kept while offline.
--- @type string|nil
local gSerial = nil
--- The settings last written, which later writes build on until a handoff shows them or CONFIRM_MS pass.
--- @type { settings: table, at: integer }|nil
local gWritten = nil

--- schluter_thermostat's adapter: its transport is the account binding.
--- @class SchluterThermostatAdapter : ThermostatAdapter
local Adapter = {}
Adapter.__index = Adapter

--- The settings a write starts from: the last written while it is unconfirmed, else the device's.
--- @return table
local function base()
  local from = gDevice
  if gWritten and C4:GetTime() - gWritten.at < CONFIRM_MS then
    from = gWritten.settings
  end
  return JSON:decode(JSON:encode(from))
end

--- The Schluter datetime of the next scheduled change, where a temporary hold ends.
--- @param settings table
--- @return string|nil
local function comfortEndTime(settings)
  return Device.nextEventEndTime(settings, os.time(), Device.tzOffsetSeconds(settings.TZOffset))
end

--- Put one command on the account binding as the whole settings object.
--- @param cmd ThermostatCommand
function Adapter:send(cmd)
  if not gDevice then
    return
  end
  local settings = base()
  if cmd.kind == "state" then
    if cmd.sets.hvacMode then
      Device.applyHvacMode(settings, cmd.hvacMode)
    end
    if cmd.sets.holdMode then
      Device.applyHold(settings, cmd.holdMode, comfortEndTime(settings))
    end
    if cmd.sets.heat then
      Device.applySetpoint(settings, cmd.heat, comfortEndTime(settings))
    end
  elseif cmd.kind == "entries" then
    for _, entry in ipairs(cmd.entries) do
      Device.applyScheduleEntry(settings, entry)
    end
    Device.normalizeSchedule(settings)
  else
    return
  end
  gWritten = { settings = settings, at = C4:GetTime() }
  SendToProxy(ACCOUNT_BINDING, constants.CMD.SET_THERMOSTAT, { JSON = JSON:encode(settings) })
end

--- The account hands the thermostat over on every poll and whenever this driver binds: there is nothing to
--- ask it for.
function Adapter:refresh() end

local thermostat = Thermostat.new(setmetatable({}, Adapter), {
  api = 2,
  outputs = { temperature = TEMP_OUTPUT_BINDING },
  holds = "device",
})

--- What the thermostat takes.
--- @param settings table
--- @return ThermostatDevice
local function deviceOf(settings)
  --- @type ThermostatDevice
  return {
    ranges = { heat = Device.range(settings) },
    schedule = type(settings.Schedules) == "table" and #settings.Schedules > 0,
    feedback = { waitMs = CONFIRM_MS, retryMs = RETRY_MS },
  }
end

--- The thermostat's state. Off is a permanent hold at the minimum, shown as Off with no hold.
--- @param settings table
--- @return ThermostatReport
local function reportOf(settings)
  local off = Device.isOff(settings)
  --- @type ThermostatReport
  return {
    kind = "push",
    temperature = Device.schluterToC(settings.Temperature),
    heat = Device.schluterToC(settings.SetPointTemp),
    hvacMode = off and "Off" or "Heat",
    hvacState = settings.Heating == true and "Heat" or "Off",
    holdMode = not off and Device.MODE_TO_HOLD[Device.currentMode(settings)] or "Off",
  }
end

--- Whether a handoff shows the settings last written.
--- @param settings table
--- @return boolean
local function shows(settings)
  local written = gWritten and gWritten.settings
  if not written then
    return false
  end
  local mode = Device.currentMode(written)
  return Device.currentMode(settings) == mode
    and (mode == Device.MODE.AUTO or tonumber(settings.SetPointTemp) == tonumber(written.SetPointTemp))
    and Device.sameSchedule(settings.Schedules, written.Schedules)
end

-- ─── Account handoff handlers (account → this companion) ────────────────────

--- The account hands over the current Schluter thermostat object.
function RFP.updateThermostat(idBinding, _strCommand, tParams)
  log:trace("RFP.updateThermostat(%s)", idBinding)
  local ok, device = pcall(JSON.decode, JSON, Select(tParams, "JSON") or "")
  if not ok or type(device) ~= "table" then
    return
  end
  device = device.Thermostat or device
  -- Another thermostat was bound: what the last one reported and was sent isn't this one's. Told by its serial number,
  -- since the account's handoff can come before this driver hears of the bind.
  local serial = tostring(device.SerialNumber)
  if gSerial and gSerial ~= serial then
    gWritten = nil
    thermostat:bound()
  end
  gSerial = serial
  gDevice = device
  if shows(device) then
    gWritten = nil
  end
  C4:UpdateProperty("Serial ID", tostring(device.SerialNumber))
  if device.Online ~= true then
    C4:UpdateProperty("Driver Status", "Offline")
    thermostat:lost()
    return
  end
  C4:UpdateProperty("Driver Status", "Online")
  thermostat:declare(deviceOf(device))
  local entries, skipped = Device.scheduleEntries(device)
  if skipped > 0 then
    log:warn("Skipping %d schedule entries: the device reported no setpoint for them", skipped)
  end
  thermostat:entries(entries)
  thermostat:report(reportOf(device))
end

--- The thermostat is gone / account logged out.
function RFP.goOffline(idBinding, _strCommand)
  log:trace("RFP.goOffline(%s)", idBinding)
  gDevice, gWritten = nil, nil
  C4:UpdateProperty("Serial ID", "")
  C4:UpdateProperty("Driver Status", "Offline")
  thermostat:lost()
end

-- ─── Property + lifecycle ──────────────────────────────────────────────────

function OPC.Log_Level(propertyValue)
  log:setLogLevel(propertyValue)
end

function OPC.Log_Mode(propertyValue)
  log:setLogMode(propertyValue)
  CancelTimer("LogMode")
  if not log:isEnabled() then
    return
  end
  SetTimer("LogMode", 3 * ONE_HOUR, function()
    UpdateProperty("Log Mode", "Off", true)
  end)
end

function OPC.Driver_Status(_v)
  if not gInitialized then
    UpdateProperty("Driver Status", "Initializing", false)
  end
end

function OPC.Driver_Version()
  C4:UpdateProperty("Driver Version", C4:GetDriverConfigInfo("version"))
end

--#ifdef DRIVERCENTRAL
function OPC.Automatic_Updates(propertyValue)
  if not gInitialized then
    return
  end
  updateSettings:share("Automatic Updates", propertyValue)
end

--- An update setting changed on another item.
function EC.SET_UPDATE_SETTING(params)
  log:trace("EC.SET_UPDATE_SETTING(%s)", params)
  updateSettings:take(params)
end

--- Not logged: the value is the code.
function OPC.Support_Code(propertyValue)
  supportCode:enter(propertyValue)
end

--- Turns Cloud Monitoring on or off.
--- @param propertyValue string
function OPC.Cloud_Monitoring(propertyValue)
  diagnostics:setEnabled(propertyValue == "Enabled")
end

--- Prints a diagnostics report, and sends it while Cloud Monitoring is on.
function EC.DiagnosticsSnapshot()
  diagnostics:dumpSnapshot()
end
--#endif

--- Shows the thermostat only in the room it is in, and connects it to no other room.
function EC.Show_Only_in_This_Room()
  log:trace("EC.Show_Only_in_This_Room()")
  KeepOnlyInThisRoom()
end

function OnDriverInit()
  --#ifdef DRIVERCENTRAL
  drivercentral:startClient()
  --#else
  C4:AllowExecute(true)
  --#endif
  gInitialized = false
  gDevice, gSerial, gWritten = nil, nil, nil
  log:setLogName(C4:GetDeviceData(C4:GetDeviceID(), "name"))
  log:setLogLevel(Properties["Log Level"])
  log:setLogMode(Properties["Log Mode"])
  log:trace("OnDriverInit()")
  values:restoreValues()
end

function OnDriverLateInit()
  log:trace("OnDriverLateInit()")
  if not CheckMinimumVersion("Driver Status") then
    return
  end
  -- The router runs each handler in its own xpcall and reports its error, so the rest still run.
  for p, _ in pairs(Properties) do
    OnPropertyChanged(p)
  end
  gInitialized = true
  -- Settle Driver Status now that init is done; the replay above left it at
  -- "Initializing" via the OPC.Driver_Status guard.
  C4:UpdateProperty("Driver Status", "Waiting for thermostat")
  thermostat:start()
end

--#ifdef DRIVERCENTRAL
OnDriverLateInit = diagnostics:wrapLateInit(OnDriverLateInit)
--#endif
