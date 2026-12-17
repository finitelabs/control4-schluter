-- The account driver's companions: a thermostat found for the first time gets one by itself, Add Thermostats gives
-- every thermostat one, each in the room its name names, an unconnected one is reused and renamed, a deleted one stays
-- deleted until the action, an update adds nothing for thermostats it had, and companions of thermostats removed from
-- the account are renamed.
--
-- Run from the driver root:
--   make test
-- or:
--   ./test/run_test.sh test_add_thermostats.lua

local T = require("testlib")

require("c4_shim")

local root = (debug.getinfo(1, "S").source:match("^@(.*[/\\])") or "./") .. ".."
local DRIVER = root .. "/drivers/schluter/driver.lua"

local deferred = require("deferred")
require("drivers-common-public.global.lib")
require("drivers-common-public.global.timer")
local constants = require("constants")

-- ─── Scripted Schluter cloud ───────────────────────────────────────────────

local function resolved(value)
  local d = deferred.new()
  d:resolve(value)
  return d
end

local function thermostat(serial, room)
  return {
    SerialNumber = serial,
    Room = room,
    RegulationMode = 1,
    SetPointTemp = 3111,
    Temperature = 3130,
    Online = true,
  }
end

local thermostats = {
  thermostat(111, "Master Bathroom Floor"),
  thermostat(222, "Kitchen"),
  thermostat(333, "Garage Slab"),
}
local fake = {}
function fake.isAuthenticated()
  return true
end
function fake.authenticate()
  return resolved(true)
end
function fake.logout() end
function fake.getThermostats()
  return resolved(JSON:decode(JSON:encode(thermostats)))
end
function fake.setThermostat(_, _serial, settings)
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

local props = {}
C4.UpdateProperty = function(_, name, value)
  props[name] = value
  Properties[name] = value
end
C4.SendToProxy = function() end
C4.FireEventByID = function() end
RefreshNavs = function() end

local told = {}
local sendToDevice = C4.SendToDevice
C4.SendToDevice = function(self, deviceId, command, params, ...)
  if command == "SET_DEVICE_HIDDEN_STATE" then
    told[#told + 1] = { room = deviceId, proxy = params.DEVICE_ID, hidden = params.IS_HIDDEN }
  end
  return sendToDevice(self, deviceId, command, params, ...)
end

-- ─── A project: rooms, an unconnected companion, and this driver ────────────

local ME = C4:GetDeviceID()
local FILE = "schluter_thermostat.c4z"
local ACCOUNT_ROOM, MASTER, KITCHEN, BATH = 19, 40, 41, 42
local SPARE = 800

ShimSetDevices({
  [ACCOUNT_ROOM] = { deviceName = "Utility", driverFileName = "roomdevice.c4i" },
  [MASTER] = { deviceName = "Master Bathroom", driverFileName = "roomdevice.c4i" },
  [KITCHEN] = { deviceName = "Kitchen", driverFileName = "roomdevice.c4i" },
  [BATH] = { deviceName = "Bathroom", driverFileName = "roomdevice.c4i" },
  [SPARE] = {
    deviceName = "Schluter Thermostat",
    driverFileName = FILE,
    roomId = BATH,
    proxies = { [SPARE + 1] = true },
  },
  [SPARE + 1] = { deviceName = "Schluter Thermostat", driverFileName = "thermostatV2.c4i", roomId = BATH },
  [ME] = { deviceName = "Schluter", driverFileName = "schluter.c4z", roomId = ACCOUNT_ROOM },
})
ShimSetRoom(ACCOUNT_ROOM)
ShimSetDriverFiles({ FILE })

--- @param serial integer
--- @return integer|nil companion
--- @return integer|nil proxy
local function companionOf(serial)
  local binding = require("lib.bindings"):getDynamicBinding(constants.BINDING_NAMESPACE, tostring(serial))
  local id = binding and next(C4:GetBoundConsumerDevices(ME, binding.bindingId) or {})
  return id, id and tonumber((C4:GetProxyDevicesById(id)))
end

--- @param deviceId integer|nil
--- @return integer|nil
local function roomOf(deviceId)
  local device = deviceId and C4:GetDevices({ DeviceIds = tostring(deviceId) })[deviceId]
  return device and device.roomId
end

--- Answers every add and fires the setup's own timers, not the account's, until the setup under way ends.
local function settle()
  local companions = require("lib.companions")
  for _ = 1, 50 do
    ShimAnswerAdds()
    local names = {}
    for name in pairs(rawget(_G, "Timer") or {}) do
      if type(name) == "string" and not name:find("^Schluter") and name ~= "UpdateCheck" then
        names[#names + 1] = name
      end
    end
    if #names > 0 then
      ShimFireTimers(unpack(names))
    end
    if not companions.running and ShimPendingAdds() == 0 then
      break
    end
  end
end

--- A read of the account, and whatever setup it starts, to its end.
local function read()
  EC.Refresh_Thermostats()
  settle()
end

--- @return integer
local function companionCount()
  local n = 0
  for _ in pairs(C4:GetDevicesByC4iName(FILE) or {}) do
    n = n + 1
  end
  return n
end

C4.GetDriverConfigInfo = function(_, key)
  return ({ minimum_os_version = "3.3.0", version = "20261217", model = "Schluter" })[key]
end
C4.GetVersionInfo = function()
  return { version = "4.3.0" }
end
Properties["Log Level"] = "3 - Info"
Properties["Log Mode"] = "Off"
package.preload["cloud-client-byte"] = function()
  return {}
end
-- A product id keeps the license gate from stopping the account at its load.
require("lib.drivercentral").PRODUCT_ID = 999

dofile(DRIVER)
OnDriverInit()
ShimLateInit()

T.section("the first read sets up every thermostat by itself")
read()
T.eq("the unconnected companion is reused for the first by name, Garage Slab", select(1, companionOf(333)), SPARE)
T.eq("and renamed for it", C4:GetDeviceDisplayName(SPARE + 1), "Garage Slab")
T.eq("it is left in the room it was in", roomOf(SPARE), BATH)
local kitchen, kitchenProxy = companionOf(222)
T.truthy("Kitchen gets a new one", kitchen and kitchen ~= SPARE)
T.eq("in the room of the same name", roomOf(kitchen), KITCHEN)
T.eq("named for the thermostat", C4:GetDeviceDisplayName(kitchenProxy), "Kitchen")
local bath = companionOf(111)
T.eq("Master Bathroom Floor goes in Master Bathroom, not Bathroom", roomOf(bath), MASTER)
local hidden = false
for _, t in ipairs(told) do
  hidden = hidden or t.hidden
end
T.eq("no room is told to hide one", hidden, false)
T.eq("Driver Status when done", props["Driver Status"], "Connected (3 thermostats)")
T.eq("three companions in all", companionCount(), 3)

T.section("a read that finds nothing new adds nothing, and the action adds nothing either")
read()
T.eq("no new companion from the read", companionCount(), 3)
EC.Add_Thermostats()
T.contains("Driver Status says so", props["Driver Status"], "already has a driver")
settle()
T.eq("none from the action", companionCount(), 3)

T.section("a new thermostat gets one by itself, in the account's room when no room name matches as whole words")
thermostats[#thermostats + 1] = thermostat(444, "Kitchenette")
read()
local nook = companionOf(444)
T.truthy("Kitchenette gets one", nook)
T.eq("in the account driver's room, not Kitchen", roomOf(nook), ACCOUNT_ROOM)

T.section("a companion the integrator deletes stays deleted until Add Thermostats")
C4:Unbind(nook, 5002)
ShimSetDeviceHidden(nook, true)
thermostats[#thermostats + 1] = thermostat(555, "Office")
read()
T.truthy("the next new thermostat gets one", companionOf(555))
T.eq("the deleted one isn't added back by itself", companionOf(444), nil)
EC.Add_Thermostats()
settle()
T.truthy("the action adds it back", companionOf(444))

T.section("a thermostat no longer on the account is marked by Add Thermostats, and unmarked when it is back")
local removed = table.remove(thermostats, 2)
-- A read keeps the thermostats it knew; a restart reads the account afresh.
dofile(DRIVER)
OnDriverInit()
ShimLateInit()
read()
EC.Add_Thermostats()
settle()
T.eq("its companion is renamed", C4:GetDeviceDisplayName(kitchenProxy), "Kitchen - REMOVED FROM SCHLUTER")
table.insert(thermostats, 2, removed)
read()
EC.Add_Thermostats()
settle()
T.eq("the suffix comes off", C4:GetDeviceDisplayName(kitchenProxy), "Kitchen")

T.section("an item updated from a version with no record adds nothing for the thermostats it had")
require("lib.persist"):delete("CompanionsSetUp")
C4:Unbind(select(1, companionOf(111)), 5002)
dofile(DRIVER)
OnDriverInit()
ShimLateInit()
read()
T.eq("a thermostat it had a binding for, left unconnected, gets none by itself", companionOf(111), nil)
thermostats[#thermostats + 1] = thermostat(666, "Den")
read()
T.truthy("one found after the update does", companionOf(666))

T.section("Reset Driver forgets every thermostat")
EC.Reset_Driver({ ["Are You Sure?"] = "Yes" })
T.eq("the record is empty", require("lib.persist"):get("CompanionsSetUp"), {})

T.finish()
