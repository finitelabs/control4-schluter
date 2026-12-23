-- The Smart Thermostat client against a scripted cloud: signing in and out, the canonical thermostat and weekly
-- schedule it reads, the requests a write turns into, and what the account driver does with it.
--
-- Run from the driver root:
--   make test
-- or:
--   ./test/run_test.sh test_schluter_smart_client.lua

local T = require("testlib")
require("c4_shim")

local deferred = require("deferred")
local http = require("lib.http")
require("drivers-common-public.global.lib")
require("drivers-common-public.global.timer")

local Device = require("schluter.thermostat")
local Smart = require("schluter.client.smart")

local HOST = "https://schluterditraheat.com/api"
local SERIAL = "a1b2c3d4e5f60718"

-- ─── Scripted cloud ──────────────────────────────────────────────────────────

local cloud
local function reset()
  cloud = {
    requests = {},
    attributes = {
      setpointMode = "auto",
      roomSetpoint = 21.11,
      roomSetpointMin = 5,
      roomSetpointMax = 32,
      roomTemperatureDisplay = { status = "on", value = 19.44 },
      outputPercentDisplay = { percent = 40, sourceType = "heating" },
    },
    schedule = {},
    fail = {},
  }
  for _, day in ipairs({ "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday" }) do
    local periods = {}
    for i = 0, 7 do
      periods[i + 1] = { day = day, period = i, type = "disabled" }
    end
    periods[1] = { day = day, period = 0, type = "hour", time = "6:00", value = 21 }
    periods[2] = { day = day, period = 1, type = "hour", time = "22:30", value = 18.5 }
    cloud.schedule[day] = periods
  end
end

--- What the cloud answers, and what it keeps of a write.
local function answer(method, path, body)
  if path == "/login" then
    return { session = "session-" .. #cloud.requests, refreshToken = "r", account = { id = 201 } }
  elseif path == "/logout" then
    return { success = true }
  elseif path:match("^/locations") then
    return { { id = 245, name = "Home" } }
  elseif path:match("^/groups") then
    return { { id = 528, name = "Foyer" } }
  elseif path:match("^/devices") then
    return { { id = 995, identifier = SERIAL, name = "Tile Floor", family = "740", ["group$id"] = 528 } }
  elseif method == "PUT" and path:match("/attribute$") then
    for k, v in pairs(body) do
      cloud.attributes[k] = v
    end
    return body
  elseif path:match("/attribute%?") then
    return cloud.attributes
  elseif method == "PUT" then
    local day, period = path:match("/schedule/(%a+)/(%d)$")
    local slot = { day = day, period = tonumber(period), type = body.type }
    if body.type == "hour" then
      slot.time, slot.value = body.time, body.value
    end
    cloud.schedule[day][tonumber(period) + 1] = slot
    return slot
  end
  return cloud.schedule[path:match("day=(%a+)")]
end

http.request = function(_, method, url, data, headers)
  local path = url:sub(#HOST + 1)
  local body = data and JSON:decode(data) or nil
  cloud.requests[#cloud.requests + 1] = { method = method, path = path, body = body, headers = headers }
  for pattern, failure in pairs(cloud.fail) do
    if path:match(pattern) then
      if failure.reject then
        return deferred.new():reject(failure.reject)
      end
      return deferred.new():resolve({ code = 200, body = { error = { code = failure.code } } })
    end
  end
  return deferred.new():resolve({ code = 200, body = JSON:decode(JSON:encode(answer(method, path, body))) })
end

local timers = {}
SetTimer = function(name, ms, callback)
  timers[name] = { delay = ms, callback = callback }
end
CancelTimer = function(name)
  timers[name] = nil
end

--- What a deferred settled with.
local function settled(d)
  local out = {}
  d:next(function(value)
    out.value = value
  end, function(err)
    out.err = err
  end)
  return out
end

--- The requests since the last call, as "METHOD path" with a PUT's body.
local function sent()
  local list = {}
  for _, r in ipairs(cloud.requests) do
    list[#list + 1] = r.method == "PUT" and { r.path, r.body } or r.method .. " " .. r.path
  end
  cloud.requests = {}
  return list
end

local function signedIn()
  reset()
  local client = Smart:new()
  client:authenticate("owner@example.com", "pw")
  sent()
  return client
end

local function read(client)
  local out = settled(client:getThermostats())
  return out.value and out.value[1], out.err
end

-- ─── Session ─────────────────────────────────────────────────────────────────

T.section("signing in")
reset()
local client = Smart:new()
local out = settled(client:authenticate("owner@example.com", "pw"))
T.eq("resolves", out.value, true)
T.eq("and holds a session", client:isAuthenticated(), true)
T.eq("with the account's credentials", cloud.requests[1].body, {
  username = "owner@example.com",
  password = "pw",
  interface = "schluter",
  stayConnected = 1,
})
client:getThermostats()
T.eq("which every read carries", cloud.requests[2].headers["session-id"], "session-1")
sent()
client:logout()
T.eq("signing out tells the cloud", sent(), { "GET /logout" })
T.eq("and drops the session", client:isAuthenticated(), false)
client:logout()
T.eq("once", sent(), {})

T.section("a sign-in the cloud refuses")
for _, case in ipairs({
  { "a wrong password isn't retried", { code = "USRBADLOGIN" }, 1, nil },
  { "nor is a 401", { reject = { code = 401, error = "HTTP 401" } }, 1, nil },
  { "too many sessions waits five minutes", { code = "ACCSESSEXC" }, -1, 300 },
  { "so does a 429", { reject = { code = 429, error = "HTTP 429" } }, -1, 300 },
  { "a locked account waits half an hour", { code = "USRLOCKED" }, -1, 1800 },
  { "a network failure takes the usual retry", { reject = { error = "timed out" } }, -1, nil },
}) do
  reset()
  cloud.fail["^/login"] = case[2]
  local err = settled(Smart:new():authenticate("a", "b")).err or {}
  T.eq(case[1], { err.errorCode, err.retryAfterS }, { case[3], case[4] })
end

T.section("a sign-in replaced while in flight")
reset()
client = Smart:new()
local held = deferred.new()
local request = http.request
http.request = function()
  return held
end
out = settled(client:authenticate("a", "b"))
http.request = request
client:authenticate("a", "c")
sent()
held:resolve({ code = 200, body = { session = "late", account = { id = 1 } } })
T.eq("never settles", out, {})
T.eq("and gives its session back", { cloud.requests[1].path, cloud.requests[1].headers["session-id"] }, {
  "/logout",
  "late",
})
T.eq("keeping the newer one", client:isAuthenticated(), true)

-- ─── Reading ─────────────────────────────────────────────────────────────────

T.section("a thermostat as the drivers read it")
client = signedIn()
local t = read(client)
T.eq("its serial number", t.SerialNumber, SERIAL)
T.eq("named after its room", t.Room, "Foyer")
T.eq("online", t.Online, true)
T.eq("in hundredths of a degree", { t.Temperature, t.SetPointTemp, t.MinTemp, t.MaxTemp }, { 1944, 2111, 500, 3200 })
T.eq("heating", t.Heating, true)
T.eq("following its schedule", Device.currentMode(t), Device.MODE.AUTO)
T.eq("a week of six periods a day", { #t.Schedules, #t.Schedules[1].Events }, { 7, 6 })
T.eq("a period in use", t.Schedules[1].Events[2], { Clock = "22:30:00", TempFloor = 1850, Active = true })
T.eq("an unused one", t.Schedules[1].Events[3], { Clock = "00:00:00", TempFloor = 500, Active = false })
local entries, skipped = Device.scheduleEntries(t)
T.eq("every entry can be shown", { #entries, skipped }, { 42, 0 })
sent()
read(client)
T.eq("read again, only its state is asked for", #sent(), 1)
client:getThermostats(true)
T.eq("a full read asks for the devices and the week too", #sent(), 11)

for _, case in ipairs({
  { "autoBypass", Device.MODE.UNTIL, 2111, false },
  { "manual", Device.MODE.PERMANENT, 2111, false },
  { "off", Device.MODE.PERMANENT, 500, true },
  { "frostProtection", Device.MODE.PERMANENT, 500, true },
}) do
  cloud.attributes.setpointMode = case[1]
  t = read(client)
  T.eq(case[1], { Device.currentMode(t), t.SetPointTemp, Device.isOff(t) }, { case[2], case[3], case[4] })
end

T.section("a thermostat the cloud can't reach")
client = signedIn()
cloud.fail["/attribute"] = { code = "DVCCOMMTO" }
t = read(client)
T.eq("is offline, not gone", { t.SerialNumber, t.Online }, { SERIAL, false })

T.section("a device that is no thermostat")
client = signedIn()
cloud.attributes = { wifiRssi = -60 }
T.eq("is left out", settled(client:getThermostats()).value, {})

T.section("a schedule that can't be read")
client = signedIn()
cloud.fail["/schedule"] = { code = "SVCERR" }
t = read(client)
T.eq("leaves the thermostat working", { t.Online, t.Schedules }, { true, nil })
cloud.fail = {}
t = read(client)
T.eq("and is asked for again", #t.Schedules, 7)

T.section("an expired session")
client = signedIn()
cloud.fail["/attribute"] = { code = "USRSESSEXP" }
local _, err = read(client)
T.truthy("fails the read with a message", type(err) == "string", err)
T.eq("and is dropped", client:isAuthenticated(), false)

-- ─── Writing ─────────────────────────────────────────────────────────────────

local ATTRIBUTE = "/device/995/attribute"
--- The PUTs that `change` to the thermostat turns into, from the cloud in `mode`.
local function writes(mode, change)
  client = signedIn()
  cloud.attributes.setpointMode = mode
  local settings = read(client)
  sent()
  change(settings)
  local result = settled(client:setThermostat(SERIAL, settings))
  T.truthy("  accepted", result.value ~= nil, result.err)
  return sent()
end

T.section("what each change writes")
T.eq(
  "a setpoint over the schedule",
  writes("auto", function(s)
    Device.applySetpoint(s, 24.5)
  end),
  { { ATTRIBUTE, { roomSetpoint = 24.5 } } }
)
T.eq(
  "a setpoint in a permanent hold",
  writes("manual", function(s)
    Device.applySetpoint(s, 24.5)
  end),
  { { ATTRIBUTE, { roomSetpoint = 24.5 } } }
)
T.eq(
  "a permanent hold",
  writes("auto", function(s)
    Device.applyHold(s, "Permanent")
  end),
  { { ATTRIBUTE, { setpointMode = "manual" } }, { ATTRIBUTE, { roomSetpoint = 21.11 } } }
)
T.eq(
  "until next, at the setpoint the schedule has",
  writes("auto", function(s)
    Device.applyHold(s, "Until Next")
  end),
  { { ATTRIBUTE, { setpointMode = "autoBypass" } } }
)
T.eq(
  "until next, from a permanent hold",
  writes("manual", function(s)
    Device.applyHold(s, "Until Next")
  end),
  { { ATTRIBUTE, { setpointMode = "auto" } }, { ATTRIBUTE, { roomSetpoint = 21.11 } } }
)
T.eq(
  "back to the schedule",
  writes("autoBypass", function(s)
    Device.applyHold(s, "Off")
  end),
  { { ATTRIBUTE, { setpointMode = "auto" } } }
)
T.eq(
  "Off",
  writes("auto", function(s)
    Device.applyHvacMode(s, "Off")
  end),
  { { ATTRIBUTE, { setpointMode = "off" } } }
)
T.eq(
  "Heat",
  writes("off", function(s)
    Device.applyHvacMode(s, "Heat")
  end),
  { { ATTRIBUTE, { setpointMode = "auto" } } }
)

T.section("a schedule edit")
local function edit(entry)
  return function(s)
    Device.applyScheduleEntry(s, entry)
    Device.normalizeSchedule(s)
  end
end
T.eq(
  "writes that day's period alone, in its place",
  writes("auto", edit({ day = 1, index = 0, minutes = 23 * 60 + 5, enabled = true, heat = 22.5 })),
  { { "/device/995/schedule/monday/0", { type = "hour", time = "23:05", value = 22.5 } } }
)
T.eq(
  "Sunday's is Sunday's",
  writes("auto", edit({ day = 0, index = 2, minutes = 425, enabled = true, heat = 20 })),
  { { "/device/995/schedule/sunday/2", { type = "hour", time = "7:05", value = 20 } } }
)
T.eq(
  "frost protection stays on through one",
  writes("frostProtection", edit({ day = 1, index = 0, minutes = 420, enabled = true, heat = 21 })),
  { { "/device/995/schedule/monday/0", { type = "hour", time = "7:00", value = 21 } } }
)
T.eq(
  "turning one off",
  writes("auto", edit({ day = 1, index = 1, minutes = 22 * 60 + 30, enabled = false, heat = 18.5 })),
  { { "/device/995/schedule/monday/1", { type = "disabled", time = "", value = "0" } } }
)
client:getThermostats(true)
t = read(client)
T.eq("keeps its time and setpoint for the editor", t.Schedules[1].Events[2], {
  Clock = "22:30:00",
  TempFloor = 1850,
  Active = false,
})

T.section("a write the cloud drops")
client = signedIn()
local settings = read(client)
Device.applySetpoint(settings, 25)
client:setThermostat(SERIAL, settings)
cloud.attributes.roomSetpoint = 21.11
read(client)
sent()
client:setThermostat(SERIAL, settings)
T.eq("is sent again after the read that shows it", sent(), { { ATTRIBUTE, { roomSetpoint = 25 } } })
client:setThermostat(SERIAL, settings)
T.eq("and not once it has been taken", sent(), {})
cloud.fail["/attribute$"] = { code = "DVCBUSY" }
Device.applySetpoint(settings, 26)
T.truthy("a refused one fails", type(settled(client:setThermostat(SERIAL, settings)).err) == "string")
T.truthy("as does one for a thermostat the account hasn't", settled(client:setThermostat("other", settings)).err)

-- ─── Polling ─────────────────────────────────────────────────────────────────

T.section("polling")
client = signedIn()
out = settled(client:getNotification(0))
T.eq("waits five minutes", timers.SchluterPoll.delay, 5 * 60 * 1000)
T.eq("asking for nothing meanwhile", sent(), {})
timers.SchluterPoll.callback()
T.eq("then gives every thermostat", out.value and out.value.Thermostats[1].SerialNumber, SERIAL)
client:getNotification(0)
client:cancelNotification()
T.eq("a write can stop it", timers.SchluterPoll, nil)

-- ─── The account driver ──────────────────────────────────────────────────────

T.section("the account driver on the Smart Thermostat app")
reset()
local F = require("c4_fixtures")
local root = F.repoRoot()
local xml = assert(io.open(root .. "/drivers/schluter/driver.xml")):read("*a")
F.seedProperties(xml)
F.answerConfig(xml)
T.eq("an existing install stays on the E-WiFi app", Properties["Schluter App"], "Schluter DITRA-HEAT-E-WiFi")
Properties["Schluter App"] = "Schluter Smart Thermostat"
Properties["Email"], Properties["Password"] = "owner@example.com", "pw"
function C4:UpdateProperty(name, value)
  Properties[name] = value
end
local proxied = {}
function C4:SendToProxy(id, command, params)
  proxied[#proxied + 1] = { id = id, command = command, params = params }
end
local function lastSent(command)
  for i = #proxied, 1, -1 do
    if proxied[i].command == command then
      return proxied[i]
    end
  end
end
local function fire(name)
  local timer = timers[name]
  timers[name] = nil
  timer.callback()
end
F.dofileBuild(root .. "/drivers/schluter/driver.lua", "oss")
OnDriverInit()
OnDriverLateInit("DIT_STARTUP")
fire("SchluterLogin")
T.eq("signs in", Properties["Login Status"], "Logged In")
local found = Properties["Driver Status"]
T.check("finds the thermostat", found == "Connected (1 thermostat)" or found == "Adding thermostat 1 of 1...", found)
local handed = lastSent("updateThermostat")
T.eq("and hands it over", handed and JSON:decode(handed.params.JSON).SerialNumber, SERIAL)
T.eq("with no second poll beside the client's", timers.SchluterReconcile, nil)

cloud.attributes.roomSetpoint = 23
fire("SchluterPoll")
T.eq("a poll hands over a change", JSON:decode(lastSent("updateThermostat").params.JSON).SetPointTemp, 2300)
T.truthy("and the next is armed", timers.SchluterPoll)

sent()
settings = JSON:decode(handed.params.JSON)
Device.applyHvacMode(settings, "Off")
RFP.setThermostat(handed.id, "setThermostat", { JSON = JSON:encode(settings) })
fire("SchluterWrite_" .. SERIAL)
T.eq("a companion's write goes out", cloud.attributes.setpointMode, "off")

cloud.fail["/attribute"] = { code = "USRSESSEXP" }
fire("SchluterPoll")
cloud.fail = {}
fire("SchluterNotify")
T.truthy("an expired session is signed in again", timers.SchluterLogin)
fire("SchluterLogin")
T.eq("and is back", Properties["Driver Status"], "Connected (1 thermostat)")

local devices = answer
answer = function(method, path, body)
  if path:match("^/devices") then
    return {}
  end
  return devices(method, path, body)
end
proxied = {}
EC.Refresh_Thermostats()
fire("SchluterPoll")
T.eq("a thermostat no longer on the account goes offline", (lastSent("goOffline") or {}).id, handed.id)
answer = devices

sent()
proxied = {}
Properties["Schluter App"] = "Schluter DITRA-HEAT-E-WiFi"
OPC.Schluter_App(Properties["Schluter App"])
T.eq("choosing the other app signs out of this one", cloud.requests[1] and cloud.requests[1].path, "/logout")
T.eq("takes its thermostats offline", (lastSent("goOffline") or {}).id, handed.id)
T.eq("stops its poll", timers.SchluterPoll, nil)
T.truthy("and signs in to the other", timers.SchluterLogin)

reset()
Properties["Schluter App"] = "Schluter Smart Thermostat"
OPC.Schluter_App(Properties["Schluter App"])
cloud.fail["^/login"] = { code = "ACCSESSEXC" }
fire("SchluterLogin")
T.eq(
  "too many sessions is shown",
  Properties["Login Status"],
  "Too many Schluter sessions; sign out of the app or website"
)
T.eq("and waited out", Properties["Driver Status"], "Not connected; retrying in 300s")

T.section("a first read that fails")
reset()
Properties["Schluter App"] = "Schluter DITRA-HEAT-E-WiFi"
OPC.Schluter_App(Properties["Schluter App"])
Properties["Schluter App"] = "Schluter Smart Thermostat"
OPC.Schluter_App(Properties["Schluter App"])
cloud.fail["^/devices"] = { reject = "timeout" }
fire("SchluterLogin")
cloud.fail = {}
T.eq("is signed in", Properties["Login Status"], "Logged In")
require("lib.companions").running = false
fire("SchluterPoll")
T.eq(
  "is made up by the next poll, which sets up the thermostat",
  Properties["Driver Status"],
  "Adding thermostat 1 of 1..."
)

T.finish()
