<!-- Copyright 2026 Finite Labs, LLC. Licensed under the GNU AGPL-3.0. -->

<style>
@media print {
   .noprint {
      visibility: hidden;
      display: none;
   }
   * {
        -webkit-print-color-adjust: exact;
        print-color-adjust: exact;
    }
}
</style>

<img alt="Schluter Thermostat" src="./images/header.png" width="500"/>

______________________________________________________________________

# <span style="color:#f78d1f">Overview</span>

> DISCLAIMER: This software is neither affiliated with nor endorsed by either
> Control4 or Schluter-Systems.

This driver represents a single Schluter DITRA-HEAT floor-heating thermostat as
a native Control4 thermostat, through the Control4 ThermostatV2 proxy. It does
not talk to the cloud itself. It binds to the **Schluter** account driver, which
hands it the device and its live state. The driver adapts its capabilities
(heat-only, heat setpoint, temperature range, schedule) to the device it is
given.

# <span style="color:#f78d1f">Index</span>

<div style="font-size: small">

- [System Requirements](#system-requirements)
- [Features](#features)
- [Compatibility](#compatibility)
- [Installer Setup](#installer-setup)
  - [Adding the Driver](#adding-the-driver)
  - [Driver Properties](#driver-properties)
    <!-- #ifdef DRIVERCENTRAL -->
    - [Cloud Settings](#cloud-settings)
    <!-- #endif -->
    - [Driver Settings](#driver-settings)
  - [Driver Actions](#driver-actions)
  - [Connections](#connections)
- [Scheduling](#scheduling)

<!-- #ifdef DRIVERCENTRAL -->

- [Developer Information](#developer-information)

<!-- #endif -->

- [Support](#support)
- [Changelog](#changelog)

</div>

# <span style="color:#f78d1f">System Requirements</span>

- Control4 OS 3.3.0 or later
- A configured **Schluter** account driver in the same project, signed in and
  reporting at least one thermostat

# <span style="color:#f78d1f">Features</span>

- Native Control4 ThermostatV2 proxy integration
- Current floor temperature, heat setpoint, and Heat/Off mode
- Hold options (Until Next, Permanent)
- Full weekly schedule read and edit via the native Control4 scheduling UI
- Capabilities (setpoint range, schedule) adapt automatically to the bound
  device
- Floor temperature exposed as a temperature-value connection for other drivers
- Temperature values communicated in Celsius, with the Control4 proxy handling
  display conversion to the project's configured scale

# <span style="color:#f78d1f">Compatibility</span>

Works with any Schluter DITRA-HEAT-E-WiFi or DITRA-HEAT-E-RS1 thermostat
discovered by the **Schluter** account driver. Schluter DITRA-HEAT is heat-only,
so cooling and dual-setpoint capabilities are not advertised.

On a DITRA-HEAT-E-RS1:

- A change made at the thermostat or in the Schluter app shows in Control4
  within five minutes. A schedule change made there shows within an hour, or at
  once with the **Schluter** driver's **Refresh Thermostats** action.
- Frost Safe mode shows as Off.

# <span style="color:#f78d1f">Installer Setup</span>

Refer to the main **Schluter** account driver documentation for account sign-in.
Once the account driver is signed in, it adds and binds one of these drivers per
thermostat, in the room the thermostat's name names, so you usually don't add
this driver yourself. Each one shows in every room's Navigators until you run
its [Show Only in This Room](#show-only-in-this-room) action.

## Adding the Driver

To add one by hand instead:

1. Install `schluter_thermostat.c4z` from the same download as the **Schluter**
   driver.
1. In Composer Pro, add the **Schluter Thermostat** driver to your project.
1. In the "Connections" tab, bind this driver's **Schluter Thermostat**
   connection to the thermostat exposed by the **Schluter** account driver.
1. The driver automatically synchronizes its state, capabilities, and schedule
   once bound. The **Serial ID** property shows which thermostat it is bound to.

## Driver Properties

<!-- #ifdef DRIVERCENTRAL -->

### Cloud Settings

#### Cloud Status (read-only)

Displays the DriverCentral cloud license status.

#### Automatic Updates \[ Off | **_On_** \]

Enables or disables automatic driver updates via DriverCentral. Changing it on
the Schluter driver or any Schluter Thermostat driver changes it on all of them.

<!-- #endif -->

### Driver Settings

#### Driver Status (read-only)

Displays the current status (e.g. `Online`, `Offline`, or
`Waiting for thermostat`).

#### Driver Version (read-only)

Displays the current version of the driver.

#### Serial ID (read-only)

The serial number of the Schluter thermostat this driver is bound to.

<!-- #ifdef DRIVERCENTRAL -->

#### Log Level \[ 0 - Fatal | 1 - Error | 2 - Warning | **_3 - Info_** | 4 - Debug \]

Sets the logging level. Default is `3 - Info`. While a Support Code has
Composer's Lua tab open, it also offers `5 - Trace` and `6 - Ultra`.

<!-- #else -->

#### Log Level \[ 0 - Fatal | 1 - Error | 2 - Warning | **_3 - Info_** | 4 - Debug | 5 - Trace | 6 - Ultra \]

Sets the logging level. Default is `3 - Info`.

<!-- #endif -->

#### Log Mode \[ **_Off_** | Print | Log | Print and Log \]

Sets the logging mode. Default is `Off`.

<!-- #ifdef DRIVERCENTRAL -->

#### Support Code

Leave it blank unless Finite Labs support gives you a code: for an hour, it
opens Composer's Lua tab to this driver and adds `5 - Trace` and `6 - Ultra` to
Log Level.

#### Cloud Monitoring \[ Disabled | **_Enabled_** \]

When Enabled, the driver sends Finite Labs a short report once an hour, and a
report of each error it hits, at most 10 a minute, so problems in the driver can
be found and fixed. Set it to Disabled to send nothing.

A report holds the controller's MAC address and OS version, the driver's name,
version, device ID and DriverCentral license status, how much memory the driver
uses, and the sizes of its largest internal tables. An error report also holds
the error message and where in the driver it happened. Before a message is sent,
anything in it that looks like a password, token, key, network address or email
address is removed.

The Diagnostics Snapshot action prints a report in the Lua output, and sends it
only while Cloud Monitoring is Enabled.

<!-- #endif -->

## Driver Actions

### Show Only in This Room

Shows this thermostat in the Navigators of the room it is in, and hides it in
every other room. Run it once the account driver has added it, and again after
moving it to another room. The Lua output says what it did. A room doesn't use
this thermostat as its own temperature control, as it reads the floor, and the
action doesn't connect it as one.

## Connections

### Thermostat (provider)

The Control4 ThermostatV2 proxy connection, automatically managed by the driver.
Program against this like any Control4 thermostat.

### Schluter Thermostat (consumer)

Bind this to a thermostat exposed by the **Schluter** account driver. This is
how the driver receives its device and live state.

### Temperature (provider)

Outputs the thermostat's current floor temperature to other Control4 drivers via
a `TEMPERATURE_VALUE` connection (both Celsius and Fahrenheit).

# <span style="color:#f78d1f">Scheduling</span>

The thermostat's weekly schedule is read from Schluter and shown in the native
Control4 thermostat scheduling UI, with six events per day. The weekday and
weekend programs come straight from the device, so each day reflects what the
thermostat is actually running. Editing an event in Control4 writes it back to
the thermostat.

On a DITRA-HEAT-E-WiFi, Schluter groups days that share the same program (for
example all weekdays): editing any day in a group updates the whole group,
matching the thermostat's own behavior. To control a day independently, separate
it from its group in the Schluter DITRA-HEAT-E-WiFi app first.

On a DITRA-HEAT-E-RS1, each day is edited on its own. The thermostat has eight
periods a day and Control4 shows the first six; edit the last two in the
Schluter app.

Setting a temperature outside the schedule puts the thermostat into a hold at
that setpoint. Set the hold to Off to resume the schedule. Turning the
thermostat from Off back to Heat also resumes it.

<!-- #ifdef DRIVERCENTRAL -->

# <span style="color:#f78d1f">Developer Information</span>

<p align="center">
<img alt="Finite Labs" src="./images/finite-labs-logo.png" width="400"/>
</p>

Copyright © 2026 Finite Labs LLC

All information contained herein is, and remains the property of Finite Labs LLC
and its suppliers, if any. The intellectual and technical concepts contained
herein are proprietary to Finite Labs LLC and its suppliers and may be covered
by U.S. and Foreign Patents, patents in process, and are protected by trade
secret or copyright law. Dissemination of this information or reproduction of
this material is strictly forbidden unless prior written permission is obtained
from Finite Labs LLC. For the latest information, please visit
https://drivercentral.io/platforms/control4-drivers/utility/schluter

<!-- #endif -->

# <span style="color:#f78d1f">Support</span>

<!-- #ifdef DRIVERCENTRAL -->

If you have any questions or issues integrating this driver with Control4, you
can contact us at [%%SUPPORT_EMAIL%%](mailto:__SUPPORT_EMAIL__) or call/text us
at [%%SUPPORT_PHONE%%](tel:__SUPPORT_PHONE__).

<!-- #else -->

If you have any questions or issues integrating this driver with Control4, you
can file an issue on GitHub:

https://github.com/finitelabs/control4-schluter/issues/new

<a href="https://www.buymeacoffee.com/derek.miller" target="_blank"><img src="https://cdn.buymeacoffee.com/buttons/v2/default-yellow.png" alt="Buy Me A Coffee" style="height: 60px !important;width: 217px !important;" ></a>

<!-- #endif -->

<!-- #embed-changelog -->
