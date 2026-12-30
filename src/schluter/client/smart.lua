--- Smart Thermostat backend: the schluterditraheat.com cloud the DITRA-HEAT-E-RS1 uses.
---
--- It speaks the same contract as schluter.client.legacy and translates to and from the
--- canonical thermostat object, so the account and companion drivers don't change with it.
---
--- API surface (Celsius throughout; an error may arrive as HTTP 200 with { error = { code } }):
---   POST /login                                  -> { session, account = { id } }
---   GET  /logout
---   GET  /locations?account$id=                  -> { id }[]
---   GET  /devices?location$id=                   -> { id, identifier, name, group$id }[]
---   GET  /groups?location$id=&type=room          -> { id, name }[]
---   GET  /device/{id}/attribute?attributes=a,b   -> { a, b }
---   PUT  /device/{id}/attribute                  one attribute per request
---   GET  /device/{id}/schedule?day=monday        -> { period, type, time, value }[8]
---   PUT  /device/{id}/schedule/{day}/{period}    { type, time, value }
---
--- The cloud pushes nothing, so getNotification polls. Requests go one at a time: it limits how fast they come.

local deferred = require("deferred")
local http = require("lib.http")
local log = require("lib.logging")
local Device = require("schluter.thermostat")
local JSON = require("JSON")

require("lib.utils")
require("drivers-common-public.global.lib")
require("drivers-common-public.global.timer")

local DEFAULT_HOST = "https://schluterditraheat.com"
local INTERFACE = "schluter"
--- The web app names itself in this header at sign-in.
local REQUESTER = '{"web-app":{"interface":"schluter","app-version":"1.13.3"}}'

--- Five minutes is the fastest the cloud's operator asks to be polled, and a session left idle for ten expires.
local POLL_INTERVAL_S = 5 * 60
--- The device list and the weekly schedules change rarely and take many requests, so they are read this often.
local SLOW_READ_S = 60 * 60
--- The account is limited for a while: too many sessions, sign-ins or requests.
local LIMITED_RETRY_S = 5 * 60
local LOCKED_RETRY_S = 30 * 60

local POLL_TIMER = "SchluterPoll"

local ATTRIBUTES = table.concat({
  "setpointMode",
  "roomSetpoint",
  "roomSetpointMin",
  "roomSetpointMax",
  "roomTemperatureDisplay",
  "outputPercentDisplay",
}, ",")

--- The setpoint range of a thermostat that reports none, in °C × 100.
local DEFAULT_MIN, DEFAULT_MAX = 500, 3200

--- Schedule day names by canonical day (1 Monday to 7 Sunday).
local DAYS = { "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday" }
--- The thermostat has eight periods a day and Control4's schedule editor shows six.
local SHOWN_PERIODS = 6

--- @alias SchluterSmartMode "auto"|"autoBypass"|"manual"|"off"|"frostProtection"

--- Error codes by what they mean for the caller.
local BAD_LOGIN = { USRBADLOGIN = true, USRUNKN = true }
local LOCKED = { USRLOCKED = true }
local LIMITED = {
  ACCSESSEXC = "Too many Schluter sessions; sign out of the app or website",
  ACCRATELIMIT = "Schluter is limiting sign-ins",
  ACCDAYREQMAX = "Schluter's daily request limit was reached",
}
local SESSION_EXPIRED = "USRSESSEXP"

--- @class SchluterSmartError
--- @field code string|nil The cloud's error code.
--- @field status number|nil The HTTP status.
--- @field message string

--- @class SchluterSmartDevice
--- @field id number
--- @field serial string
--- @field room string|nil

--- @class SchluterSmartState What the cloud last reported or took.
--- @field mode SchluterSmartMode
--- @field setpoint number|nil °C × 100

--- @class SchluterSmartClient
--- @field polls boolean getNotification reads every thermostat itself, so the caller needs no reconcile of its own.
local Client = {}
Client.__index = Client
Client.polls = true

--- @param config table|nil { host?: string }
--- @return SchluterSmartClient
function Client:new(config)
  config = config or {}
  local instance = setmetatable({}, self)
  instance._api = (config.host or DEFAULT_HOST) .. "/api"
  instance._sessionId = nil
  instance._accountId = nil
  --- Retires a sign-in still in flight when a newer one, or a sign-out, replaces it.
  instance._signIn = 0
  instance:_forget()
  return instance
end

--- Drop everything read from the account.
function Client:_forget()
  --- @type SchluterSmartDevice[]|nil
  self._devices = nil
  self._devicesAt = 0
  --- @type table<string, SchluterSmartState>
  self._states = {}
  --- Canonical Schedules[] by serial number.
  --- @type table<string, table[]>
  self._schedules = {}
  --- @type table<string, integer>
  self._schedulesAt = {}
  --- Counts writes by serial number, so a read sent before one doesn't overwrite what it wrote.
  --- @type table<string, integer>
  self._writes = {}
end

-- ─── Requests ──────────────────────────────────────────────────────────────

--- @param object any A decoded body.
--- @return string|nil code
local function errorCode(object)
  if type(object) ~= "table" or type(object.error) ~= "table" then
    return nil
  end
  return tostring(object.error.code or "unknown")
end

--- @param method "GET"|"POST"|"PUT"
--- @param path string
--- @param body table|nil
--- @param headers table<string, string>|nil
--- @return Deferred<table, SchluterSmartError>
function Client:_request(method, path, body, headers)
  local d = deferred.new()
  headers = headers or { ["session-id"] = self._sessionId }
  headers["Content-Type"] = "application/json"
  local session = self._sessionId

  --- @param code string|nil
  --- @param status number|nil
  --- @param message string
  local function fail(code, status, message)
    -- Only the session the request went out on: a newer one may be held by now.
    if session and (code == SESSION_EXPIRED or status == 401) and self._sessionId == session then
      log:info("Session expired; clearing it so the driver signs in again")
      self._sessionId = nil
    end
    d:reject({ code = code, status = status, message = message })
  end

  http:request(method, self._api .. path, body and JSON:encode(body) or nil, headers):next(function(response)
    local object = response.body
    if type(object) == "string" then
      local ok, decoded = pcall(JSON.decode, JSON, object)
      object = ok and decoded or nil
    end
    local code = errorCode(object)
    if code then
      return fail(code, response.code, string.format("%s %s answered %s", method, path, code))
    end
    d:resolve(type(object) == "table" and object or {})
  end, function(failure)
    local status = type(failure) == "table" and failure.code or nil
    local code = type(failure) == "table" and errorCode(failure.body) or nil
    local detail = type(failure) == "table" and failure.error or failure
    fail(code, status, tostring(detail) .. (code and (" (" .. code .. ")") or ""))
  end)
  return d
end

--- @param err any
--- @return string
local function messageOf(err)
  return type(err) == "table" and err.message or tostring(err)
end

-- ─── Auth / session ────────────────────────────────────────────────────────

--- @param email string
--- @param password string
--- @return Deferred<boolean, SchluterAuthError>
function Client:authenticate(email, password)
  log:trace("smart:authenticate(%s)", email)
  self:logout()
  local signIn = self._signIn
  local d = deferred.new()
  local body = { username = email, password = password, interface = INTERFACE, stayConnected = 1 }
  self:_request("POST", "/login", body, { ["SWS-Requester"] = REQUESTER }):next(function(object)
    local session = object.session
    if signIn ~= self._signIn then
      -- Replaced while in flight. The account allows few sessions, so this one is given back.
      if not IsEmpty(session) then
        self:_endSession(session)
      end
      return
    end
    if IsEmpty(session) then
      d:reject({ errorCode = -1, message = "Schluter granted no session" })
      return
    end
    self._sessionId = session
    self._accountId = type(object.account) == "table" and object.account.id or nil
    d:resolve(true)
  end, function(err)
    if signIn ~= self._signIn then
      return
    end
    if BAD_LOGIN[err.code] or (err.code == nil and err.status == 401) then
      d:reject({ errorCode = 1, message = "Invalid username or password" })
    elseif LOCKED[err.code] then
      d:reject({ errorCode = -1, message = "Schluter has locked the account", retryAfterS = LOCKED_RETRY_S })
    elseif LIMITED[err.code] or err.status == 429 then
      local message = LIMITED[err.code] or LIMITED.ACCRATELIMIT
      d:reject({ errorCode = -1, message = message, retryAfterS = LIMITED_RETRY_S })
    else
      d:reject({ errorCode = -1, message = "Login failed: " .. err.message })
    end
  end)
  return d
end

--- @return boolean
function Client:isAuthenticated()
  return self._sessionId ~= nil
end

--- Sign out. The cloud is told, since a session left open counts against the account's few until it expires.
function Client:logout()
  self._signIn = self._signIn + 1
  local session = self._sessionId
  self._sessionId = nil
  self:_forget()
  if session then
    self:_endSession(session)
  end
end

--- @param session string
function Client:_endSession(session)
  self:_request("GET", "/logout", nil, { ["session-id"] = session }):next(function() end, function(err)
    log:debug("Sign-out failed: %s", messageOf(err))
  end)
end

-- ─── Reading ───────────────────────────────────────────────────────────────

--- @param celsius any
--- @return integer|nil schluter °C × 100
local function wire(celsius)
  local c = tofinite(celsius)
  return c and Device.cToSchluter(c) or nil
end

--- @param readAt integer|nil
--- @return boolean
local function stale(readAt)
  return readAt == nil or os.time() - readAt >= SLOW_READ_S
end

--- The account's devices, each with its room's name.
--- @return Deferred<SchluterSmartDevice[], SchluterSmartError>
function Client:_readDevices()
  if self._devices and not stale(self._devicesAt) then
    return deferred.new():resolve(self._devices)
  end
  local devices = {}
  return self:_request("GET", "/locations?account$id=" .. tostring(self._accountId)):next(function(locations)
    return deferred
      .map(locations, function(location)
        local query = "?location$id=" .. tostring(location.id)
        local rooms = {}
        return self
          :_request("GET", "/groups" .. query .. "&type=room")
          :next(function(groups)
            for _, group in ipairs(groups) do
              rooms[tostring(group.id)] = group.name
            end
            return self:_request("GET", "/devices" .. query)
          end)
          :next(function(list)
            for _, device in ipairs(list) do
              if not IsEmpty(device.identifier) and device.id ~= nil then
                devices[#devices + 1] = {
                  id = device.id,
                  serial = tostring(device.identifier),
                  room = rooms[tostring(device["group$id"])] or device.name,
                }
              end
            end
          end)
      end)
      :next(function()
        self._devices, self._devicesAt = devices, os.time()
        return devices
      end)
  end)
end

--- One day's periods as canonical events. A disabled period carries no time or setpoint, so it keeps the ones
--- last seen on it, else midnight at the minimum.
--- @param periods table[]
--- @param known table|nil The day as last read.
--- @param min number
--- @return table day
--- @return boolean hidden A period Control4 can't show is in use.
local function dayOf(periods, known, min)
  local events, hidden = {}, false
  for i, period in ipairs(periods) do
    local slot = (tonumber(period.period) or (i - 1)) + 1
    local active = period.type ~= "disabled"
    if slot <= SHOWN_PERIODS then
      local last = known and known.Events[slot] or {}
      events[slot] = {
        Clock = active and Device.minutesToClock(Device.clockToMinutes(period.time)) or last.Clock or "00:00:00",
        TempFloor = active and wire(period.value) or last.TempFloor or min,
        Active = active,
      }
    elseif active then
      hidden = true
    end
  end
  return { Events = events }, hidden
end

--- The week's schedule, kept from the last read until it is due again.
--- @param device SchluterSmartDevice
--- @param min number
--- @return Deferred<table[]|nil, SchluterSmartError>
function Client:_readSchedule(device, min)
  local serial = device.serial
  if not stale(self._schedulesAt[serial]) then
    return deferred.new():resolve(self._schedules[serial])
  end
  local known, writes = self._schedules[serial], self._writes[serial]
  local week, hidden = {}, false
  return deferred
    .map({ 1, 2, 3, 4, 5, 6, 7 }, function(day)
      return self
        :_request("GET", string.format("/device/%s/schedule?day=%s", device.id, DAYS[day]))
        :next(function(periods)
          local more
          week[day], more = dayOf(periods, known and known[day], min)
          -- Each day is its own group: an edit reaches that day alone.
          week[day].WeekDayGrpNo = day
          hidden = hidden or more
        end)
    end)
    :next(function()
      if self._writes[serial] ~= writes then
        return self._schedules[serial]
      end
      if hidden then
        log:warn(
          "%s uses more than %d schedule periods in a day; Control4 shows the first %d",
          serial,
          SHOWN_PERIODS,
          SHOWN_PERIODS
        )
      end
      self._schedules[serial], self._schedulesAt[serial] = week, os.time()
      return week
    end, function(err)
      if not self:isAuthenticated() then
        return deferred.new():reject(err)
      end
      -- The thermostat still works without its schedule; the next read tries again.
      log:warn("Couldn't read the schedule of %s: %s", serial, messageOf(err))
      return known
    end)
end

--- @param device SchluterSmartDevice
--- @param attributes table
--- @return table thermostat The canonical object, with no schedule.
local function canonical(device, attributes)
  local mode = attributes.setpointMode
  local min = wire(attributes.roomSetpointMin) or DEFAULT_MIN
  local regulation, setpoint = Device.MODE.PERMANENT, wire(attributes.roomSetpoint)
  if mode == "auto" then
    regulation = Device.MODE.AUTO
  elseif mode == "autoBypass" then
    regulation = Device.MODE.UNTIL
  elseif mode == "off" or mode == "frostProtection" then
    setpoint = min
  end
  local output = attributes.outputPercentDisplay
  local temperature = type(attributes.roomTemperatureDisplay) == "table" and attributes.roomTemperatureDisplay.value
  return {
    SerialNumber = device.serial,
    Room = device.room,
    Online = true,
    Temperature = wire(temperature),
    SetPointTemp = setpoint,
    MinTemp = min,
    MaxTemp = wire(attributes.roomSetpointMax) or DEFAULT_MAX,
    Heating = type(output) == "table" and (tofinite(output.percent) or 0) > 0,
    RegulationMode = regulation,
    ScheduleMode = regulation,
    -- Its periods stay in their places, whatever their times.
    FixedPeriods = true,
  }
end

--- One thermostat's state. Nothing for a device that is no thermostat; offline for one the cloud can't reach.
--- @param device SchluterSmartDevice
--- @return Deferred<table|nil, SchluterSmartError>
function Client:_readThermostat(device)
  local serial = device.serial
  local writes = self._writes[serial]
  return self
    :_request("GET", string.format("/device/%s/attribute?attributes=%s", device.id, ATTRIBUTES))
    :next(function(attributes)
      if attributes.setpointMode == nil then
        return nil
      end
      local thermostat = canonical(device, attributes)
      if self._writes[serial] == writes then
        self._states[serial] = { mode = attributes.setpointMode, setpoint = wire(attributes.roomSetpoint) }
      end
      return self:_readSchedule(device, thermostat.MinTemp):next(function(schedules)
        -- A copy: the caller edits it, and a write is told by what differs from the one kept here.
        thermostat.Schedules = schedules and CopyTable(schedules) or nil
        return thermostat
      end)
    end, function(err)
      if tostring(err.code):match("^DVC") then
        log:debug("Schluter can't reach %s: %s", serial, err.code)
        return { SerialNumber = serial, Room = device.room, Online = false }
      end
      return deferred.new():reject(err)
    end)
end

--- Every thermostat on the account.
--- @param full boolean|nil Read the device list and schedules again too, due or not.
--- @return Deferred<table[], string>
function Client:getThermostats(full)
  log:trace("smart:getThermostats(%s)", full)
  if full then
    self._devicesAt = 0
    self._schedulesAt = {}
  end
  local list = {}
  return self
    :_readDevices()
    :next(function(devices)
      return deferred.map(devices, function(device)
        return self:_readThermostat(device):next(function(thermostat)
          list[#list + 1] = thermostat
        end)
      end)
    end)
    :next(function()
      return list
    end, function(err)
      return deferred.new():reject(messageOf(err))
    end)
end

--- @param serialNumber string
--- @return Deferred<table, string>
function Client:getThermostat(serialNumber)
  log:trace("smart:getThermostat(%s)", serialNumber)
  return self:getThermostats():next(function(list)
    for _, thermostat in ipairs(list) do
      if thermostat.SerialNumber == serialNumber then
        return thermostat
      end
    end
    return deferred.new():reject("no thermostat " .. tostring(serialNumber))
  end)
end

-- ─── Writing ───────────────────────────────────────────────────────────────

--- The attribute writes that take a thermostat from the state it is known to be in to the one asked for.
--- @param settings table
--- @param known SchluterSmartState|nil
--- @return table[] attributes One table per request.
--- @return SchluterSmartState state
local function stateWrites(settings, known)
  local regulation = Device.currentMode(settings)
  local setpoint = tonumber(settings.SetPointTemp)
  local mode = "manual"
  if Device.isOff(settings) then
    mode = "off"
  elseif regulation == Device.MODE.AUTO then
    mode = "auto"
  elseif regulation == Device.MODE.UNTIL then
    mode = "autoBypass"
  end
  local state = { mode = mode, setpoint = setpoint }
  local from = known and known.mode
  if from == "frostProtection" then
    from = "off" -- Shown as Off, so a schedule edit made while it is on leaves it on.
  end
  local holds = mode == "manual" or mode == "autoBypass"
  if known and from == mode and (not holds or known.setpoint == setpoint) then
    return {}, known
  end
  if mode == "off" or mode == "auto" then
    return { { setpointMode = mode } }, state
  end
  local hold = { roomSetpoint = Device.schluterToC(setpoint) }
  if mode == "manual" then
    return from == "manual" and { hold } or { { setpointMode = "manual" }, hold }, state
  end
  -- A hold until the next event exists only over the schedule: a new setpoint starts it.
  if from ~= "auto" and from ~= "autoBypass" then
    return { { setpointMode = "auto" }, hold }, state
  end
  if known and known.setpoint == setpoint then
    return { { setpointMode = "autoBypass" } }, state
  end
  return { hold }, state
end

--- The periods that differ between two weeks.
--- @param schedules table[]|nil
--- @param known table[]|nil
--- @return { day: integer, slot: integer, event: table }[]
local function periodWrites(schedules, known)
  local changed = {}
  if type(schedules) ~= "table" or not known then
    return changed
  end
  for day, week in ipairs(schedules) do
    for slot, event in ipairs(week.Events or {}) do
      local last = known[day] and known[day].Events[slot]
      if last and not Device.sameSchedule({ { Events = { event } } }, { { Events = { last } } }) then
        changed[#changed + 1] = { day = day, slot = slot, event = event }
      end
    end
  end
  return changed
end

--- @param event table
--- @return table period
local function periodOf(event)
  if event.Active ~= true then
    return { type = "disabled", value = "0", time = "" }
  end
  local minutes = Device.clockToMinutes(event.Clock) % 1440
  return {
    type = "hour",
    value = Device.schluterToC(event.TempFloor),
    time = string.format("%d:%02d", math.floor(minutes / 60), minutes % 60),
  }
end

--- Write what differs between the settings and the thermostat as last known.
--- @param serialNumber string
--- @param settings table Canonical thermostat object.
--- @return Deferred<table, string>
function Client:setThermostat(serialNumber, settings)
  log:trace("smart:setThermostat(%s)", serialNumber)
  local id
  for _, device in ipairs(self._devices or {}) do
    if device.serial == serialNumber then
      id = device.id
    end
  end
  if id == nil then
    return deferred.new():reject("no thermostat " .. tostring(serialNumber))
  end

  local path = string.format("/device/%s", id)
  local attributes, state = stateWrites(settings, self._states[serialNumber])
  local schedules = self._schedules[serialNumber]
  self._writes[serialNumber] = (self._writes[serialNumber] or 0) + 1

  return deferred
    .map(attributes, function(attribute)
      return self:_request("PUT", path .. "/attribute", attribute)
    end)
    :next(function()
      self._states[serialNumber] = state
      return deferred.map(periodWrites(settings.Schedules, schedules), function(change)
        local target = string.format("%s/schedule/%s/%d", path, DAYS[change.day], change.slot - 1)
        return self:_request("PUT", target, periodOf(change.event)):next(function()
          schedules[change.day].Events[change.slot] = CopyTable(change.event)
        end)
      end)
    end)
    :next(function()
      return settings
    end, function(err)
      -- Part of it may have been taken, so the next write sends everything.
      self._states[serialNumber] = nil
      return deferred.new():reject(messageOf(err))
    end)
end

--- @param serialNumber string
--- @return Deferred<table[], string>
function Client:getSchedule(serialNumber)
  log:trace("smart:getSchedule(%s)", serialNumber)
  return self:getThermostat(serialNumber):next(function(thermostat)
    return thermostat.Schedules or {}
  end)
end

--- @param serialNumber string
--- @param schedules table[]
--- @return Deferred<table, string>
function Client:setSchedule(serialNumber, schedules)
  log:trace("smart:setSchedule(%s)", serialNumber)
  return self:getThermostat(serialNumber):next(function(thermostat)
    thermostat.Schedules = schedules
    return self:setThermostat(serialNumber, thermostat)
  end)
end

-- ─── Changes ───────────────────────────────────────────────────────────────

--- Wait out the poll interval, then read every thermostat.
--- @return Deferred<{ Thermostats: table[] }, string>
function Client:getNotification()
  local d = deferred.new()
  SetTimer(POLL_TIMER, POLL_INTERVAL_S * ONE_SECOND, function()
    self:getThermostats():next(function(list)
      d:resolve({ Thermostats = list })
    end, function(err)
      log:warn("Couldn't read the thermostats: %s", err)
      d:reject(err)
    end)
  end)
  return d
end

--- @return boolean cancelled
function Client:cancelNotification()
  CancelTimer(POLL_TIMER)
  return true
end

return Client
