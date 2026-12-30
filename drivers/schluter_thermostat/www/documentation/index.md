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

A Control4 thermostat for one Schluter DITRA-HEAT-E-WiFi or DITRA-HEAT-E-RS1
floor-heating thermostat, used with the **Schluter** driver.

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
- [Holds](#holds)

<!-- #ifdef DRIVERCENTRAL -->

- [Developer Information](#developer-information)

<!-- #endif -->

- [Support](#support)
- [Changelog](#changelog)

</div>

# <span style="color:#f78d1f">System Requirements</span>

- Control4 OS 3.3+
- The **Schluter** driver, signed in to the account the thermostat is on

# <span style="color:#f78d1f">Features</span>

- Floor temperature, heat setpoint, and Heat or Off mode
- Until Next and Permanent holds
- The weekly schedule, read and edited from the Control4 scheduling screen
- Fahrenheit or Celsius, chosen in Navigator
- Floor temperature as a connection for other drivers

# <span style="color:#f78d1f">Compatibility</span>

Works with the Schluter DITRA-HEAT-E-WiFi and DITRA-HEAT-E-RS1 thermostats on
the **Schluter** driver's account. They only heat, so there is no Cool or Auto
mode.

On a DITRA-HEAT-E-RS1:

- A change made at the thermostat or in the Schluter app shows in Control4
  within five minutes. A schedule change made there shows within an hour, or at
  once with the **Schluter** driver's **Refresh Thermostats** action.
- Frost Safe mode shows as Off.

# <span style="color:#f78d1f">Installer Setup</span>

## Adding the Driver

1. Add the **Schluter** driver and sign in to the account (see that driver's
   documentation).
1. The Schluter driver adds a **Schluter Thermostat** for each thermostat on the
   account and connects it. If one is missing, run the Schluter driver's **Add
   Thermostats** action.
1. Check that it is in the right room, then run
   [Show Only in This Room](#show-only-in-this-room).
1. To add one by hand, add a **Schluter Thermostat** and bind its
   [Schluter Thermostat](#schluter-thermostat-consumer) connection. If
   Composer's Search tab doesn't list it, install `schluter_thermostat.c4z` from
   the same download as the Schluter driver first.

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

Displays the current status of the driver.

<div style="font-size: small">

| Status                   | Meaning                                                                                                                                                                    |
| ------------------------ | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `Online`                 | The thermostat is connected.                                                                                                                                               |
| `Offline`                | Schluter reports the thermostat offline, or it was removed from the account. Check the thermostat's Wi-Fi and that it still shows in the Schluter app.                     |
| `Waiting for thermostat` | Nothing has come from the **Schluter** driver yet. Check that the [Schluter Thermostat](#schluter-thermostat-consumer) connection is bound and that driver is `Connected`. |

</div>

#### Driver Version (read-only)

Displays the current version of the driver.

#### Serial ID (read-only)

Displays the serial number of the thermostat this driver is connected to.

<!-- #ifdef DRIVERCENTRAL -->

#### Log Level \[ 0 - Fatal | 1 - Error | 2 - Warning | **_3 - Info_** | 4 - Debug \]

Sets the logging level. Default is `3 - Info`. While a Support Code has
Composer's Lua tab open, it also offers `5 - Trace` and `6 - Ultra`.

<!-- #else -->

#### Log Level \[ 0 - Fatal | 1 - Error | 2 - Warning | **_3 - Info_** | 4 - Debug | 5 - Trace | 6 - Ultra \]

Sets the logging level. Default is `3 - Info`.

<!-- #endif -->

#### Log Mode \[ **_Off_** | Print | Log | Print and Log \]

Sets the logging mode. Default is `Off`. It goes back to `Off` after 3 hours.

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

Shows this thermostat in the room it is in, and hides it in every other room.
Run it again after moving the thermostat to another room. The room doesn't use
it as the room's own thermostat, because it reads the floor.

## Connections

### Schluter Thermostat (consumer)

Connects this driver to its thermostat on the **Schluter** driver. It is
normally bound for you.

### Temperature (provider)

Gives the floor temperature to another driver that takes a temperature
connection.

# <span style="color:#f78d1f">Scheduling</span>

The thermostat's weekly schedule shows on the Control4 scheduling screen, with
six events a day. A change made there is saved to the thermostat.

On a DITRA-HEAT-E-WiFi, days that share a program in Schluter change together,
so editing Monday can change every weekday. To give a day its own times,
separate it from its group in the Schluter DITRA-HEAT-E-WiFi app first.

On a DITRA-HEAT-E-RS1, each day is edited on its own. The thermostat has eight
periods a day and Control4 shows the first six; edit the last two in the
Schluter app.

# <span style="color:#f78d1f">Holds</span>

Changing the temperature holds it until the next scheduled event. If a Permanent
hold is on, it stays on at the new temperature. Set the hold to Off to go back
to the schedule.

Off mode is a permanent hold at the thermostat's lowest temperature. Turning it
back to Heat resumes the schedule.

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
