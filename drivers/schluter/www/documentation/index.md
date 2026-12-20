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

<img alt="Schluter" src="./images/header.png" width="500"/>

______________________________________________________________________

# <span style="color:#f78d1f">Overview</span>

> DISCLAIMER: This software is neither affiliated with nor endorsed by either
> Control4 or Schluter-Systems.

Integrate [Schluter DITRA-HEAT](https://www.schluter.com) floor-heating
thermostats into Control4: the DITRA-HEAT-E-WiFi and the DITRA-HEAT-E-RS1 Smart
Thermostat. This account driver signs in to your Schluter account, discovers
every thermostat on it, and exposes each one as a connection you bind to a
companion **Schluter Thermostat** driver, which appears in Control4 as a native
thermostat with setpoint, mode, and schedule control.

# <span style="color:#f78d1f">Index</span>

<div style="font-size: small">

- [System Requirements](#system-requirements)
- [Included Drivers](#included-drivers)
  - [Schluter](#schluter)
  - [Schluter Thermostat](#schluter-thermostat)
- [Compatibility](#compatibility)
- [Installer Setup](#installer-setup)
  <!-- #ifdef DRIVERCENTRAL -->
  - [DriverCentral Cloud Setup](#drivercentral-cloud-setup)
  <!-- #endif -->
  - [Driver Installation](#driver-installation)
  - [Driver Setup](#driver-setup)
    - [Driver Properties](#driver-properties)
      - [Cloud Settings](#cloud-settings)
      - [Account Settings](#account-settings)
      - [Driver Settings](#driver-settings)
    - [Driver Actions](#driver-actions)
  - [Programming Reference](#programming-reference)

<!-- #ifdef DRIVERCENTRAL -->

- [Developer Information](#developer-information)

<!-- #endif -->

- [Support](#support)
- [Changelog](#changelog)

</div>

# <span style="color:#f78d1f">System Requirements</span>

- Control4 OS 3.3.0 or later
- A Schluter account with at least one thermostat set up in its app: the
  [Schluter DITRA-HEAT-E-WiFi app](https://ditra-heat-e-wifi.schluter.com) or
  the [Schluter Smart Thermostat app](https://schluterditraheat.com)
- Internet access from the Control4 controller

# <span style="color:#f78d1f">Included Drivers</span>

## Schluter

The account driver, and the driver to add first. Choose the app your thermostats
are set up in and enter that account's email and password. It signs in to the
cloud, discovers every thermostat on the account, and creates a connection for
each one. The **Schluter Thermostat** drivers bind to those connections, so the
account driver is the only place credentials are entered and the only cloud
connection that is opened.

**Key features:**

- Cloud sign-in with your Schluter account email and password
- Automatic discovery of every thermostat on the account
- One companion thermostat driver per thermostat, added, bound, and placed in
  its room when the thermostat is first found
- Changes made at a DITRA-HEAT-E-WiFi or in its app show as they happen; those
  on a DITRA-HEAT-E-RS1 show within five minutes

## Schluter Thermostat

The companion driver. The account driver adds and binds one per physical
thermostat. Each one appears in Control4 as a native thermostat with setpoint,
mode, and schedule control.

**Key features:**

- Setpoint, Heat/Off mode, and hold control
- Full weekly schedule read and edit through the native Control4 thermostat
  scheduling UI
- Temperature values communicated in Celsius, with the Control4 proxy handling
  display conversion to the project's configured scale

# <span style="color:#f78d1f">Compatibility</span>

| Thermostat        | App                        |
| ----------------- | -------------------------- |
| DITRA-HEAT-E-WiFi | Schluter DITRA-HEAT-E-WiFi |
| DITRA-HEAT-E-RS1  | Schluter Smart Thermostat  |

The two apps have separate accounts. For a home with both thermostats, add one
**Schluter** driver for each account.

If you have a model that works and is not listed, please
[open an issue](https://github.com/finitelabs/control4-schluter/issues/new) so
it can be added.

# <span style="color:#f78d1f">Installer Setup</span>

> ⚠️ Only a **_single_** Schluter account driver instance is required per
> Schluter account. It adds a **Schluter Thermostat** driver per physical
> thermostat.

<!-- #ifdef DRIVERCENTRAL -->

## DriverCentral Cloud Setup

> If you already have the
> [DriverCentral Cloud driver](https://drivercentral.io/platforms/control4-drivers/utility/drivercentral-cloud-driver/)
> installed in your project you can continue to
> [Driver Installation](#driver-installation).

This driver relies on the DriverCentral Cloud driver to manage licensing and
automatic updates. If you are new to using DriverCentral you can refer to their
[Cloud Driver](https://help.drivercentral.io/407519-Cloud-Driver) documentation
for setting it up.

<!-- #endif -->

## Driver Installation

<!-- #ifdef DRIVERCENTRAL -->

1. Download the latest `control4-schluter.zip` from
   [DriverCentral](https://drivercentral.io/platforms/control4-drivers/utility/schluter).

1. Extract and
   [install](https://www.control4.com/help/c4/software/cpro/dealer-composer-help/content/composerpro_userguide/adding_drivers_manually.htm)
   `schluter.c4z`. The **Schluter Thermostat** driver comes with it.

1. Use the "Search" tab to find the "Schluter" driver and add it to your
   project.

1. Select the newly added driver in the "System Design" tab. You will notice
   that the `Cloud Status` reflects the license state. If you have purchased a
   license it will show `License Activated`, otherwise `Trial Running` and
   remaining trial duration. Without an active license or trial the driver logs
   out of Schluter five minutes after it loads, its thermostats go offline and
   [`Driver Status`](#driver-status-read-only) shows `No active license`; it
   logs in again as soon as a license is active.

1. You can refresh license status by selecting the "DriverCentral Cloud" driver
   in the "System Design" tab and perform the "Check Drivers" action.
   <br><img alt="Check Drivers" src="./images/check-drivers.png" width="300"/>

1. In the [Account Settings](#account-settings), choose the
   [`Schluter App`](#schluter-app--schluter-ditra-heat-e-wifi--schluter-smart-thermostat-)
   your thermostats are set up in, then enter your Schluter email and password.

1. After a few moments the [`Driver Status`](#driver-status-read-only) will
   display `Connected` with the number of thermostats found. If it fails, set
   the [`Log Mode`](#log-mode--off--print--log--print-and-log-) property to
   `Print` and re-enter the credentials, then check the Lua output window for
   details.

1. The driver then adds a "Schluter Thermostat" driver for each thermostat on
   the account, binds it, names it after the thermostat, and puts it in the room
   its name names. Each one shows in every room's Navigators until you run its
   **Show Only in This Room** action. [Add Thermostats](#add-thermostats) does
   the same on demand.

<!-- #else -->

1. Download the latest `control4-schluter.zip` from
   [Github](https://github.com/finitelabs/control4-schluter/releases/latest).

1. Extract and
   [install](https://www.control4.com/help/c4/software/cpro/dealer-composer-help/content/composerpro_userguide/adding_drivers_manually.htm)
   `schluter.c4z`. The **Schluter Thermostat** driver comes with it.

1. Use the "Search" tab to find the "Schluter" driver and add it to your
   project.

1. In the [Account Settings](#account-settings), choose the
   [`Schluter App`](#schluter-app--schluter-ditra-heat-e-wifi--schluter-smart-thermostat-)
   your thermostats are set up in, then enter your Schluter email and password.

1. After a few moments the [`Driver Status`](#driver-status-read-only) will
   display `Connected` with the number of thermostats found. If it fails, set
   the [`Log Mode`](#log-mode--off--print--log--print-and-log-) property to
   `Print` and re-enter the credentials, then check the Lua output window for
   details.

1. The driver then adds a "Schluter Thermostat" driver for each thermostat on
   the account, binds it, names it after the thermostat, and puts it in the room
   its name names. Each one shows in every room's Navigators until you run its
   **Show Only in This Room** action. [Add Thermostats](#add-thermostats) does
   the same on demand.

<!-- #endif -->

Each companion driver includes its own documentation accessible from within
Composer Pro. Refer to the **Schluter Thermostat** driver documentation for its
property, connection, and programming reference.

## Driver Setup

### Driver Properties

#### Cloud Settings

<!-- #ifdef DRIVERCENTRAL -->

##### Cloud Status (read-only)

Displays the DriverCentral cloud license status.

##### Automatic Updates \[ Off | **_On_** \]

Enables or disables automatic driver updates via DriverCentral. Changing it on
the Schluter driver or any Schluter Thermostat driver changes it on all of them.

<!-- #else -->

##### Automatic Updates \[ Off | **_On_** \]

Enables or disables automatic driver updates from GitHub releases.

##### Update Channel \[ **_Production_** | Prerelease \]

Sets the update channel considered during automatic updates from GitHub
releases.

<!-- #endif -->

#### Account Settings

##### Schluter App \[ **_Schluter DITRA-HEAT-E-WiFi_** | Schluter Smart Thermostat \]

The phone app your thermostats are set up in. Choose `Schluter Smart Thermostat`
for the DITRA-HEAT-E-RS1. The account in `Email` and `Password` must be one from
that app.

##### Email

The email address for your Schluter account.

##### Password

The password for your Schluter account.

> The Schluter Smart Thermostat service allows only a few sign-ins to an account
> at once. If `Login Status` shows `Too many Schluter sessions`, sign out of the
> app or website on devices you no longer use. The driver tries again by itself.

##### Login Status (read-only)

Displays the account sign-in state (e.g. `Logging in...`, `Logged In`, or an
error message such as `Invalid username or password`).

#### Driver Settings

##### Driver Status (read-only)

Displays the current status of the driver (e.g. `Connected (2 thermostats)`).

##### Driver Version (read-only)

Displays the current version of the driver.

<!-- #ifdef DRIVERCENTRAL -->

##### Log Level \[ 0 - Fatal | 1 - Error | 2 - Warning | **_3 - Info_** | 4 - Debug \]

Sets the logging level. Default is `3 - Info`. While a Support Code has
Composer's Lua tab open, it also offers `5 - Trace` and `6 - Ultra`.

<!-- #else -->

##### Log Level \[ 0 - Fatal | 1 - Error | 2 - Warning | **_3 - Info_** | 4 - Debug | 5 - Trace | 6 - Ultra \]

Sets the logging level. Default is `3 - Info`.

<!-- #endif -->

##### Log Mode \[ **_Off_** | Print | Log | Print and Log \]

Sets the logging mode. Default is `Off`.

<!-- #ifdef DRIVERCENTRAL -->

##### Support Code

Leave it blank unless Finite Labs support gives you a code: for an hour, it
opens Composer's Lua tab to this driver and adds `5 - Trace` and `6 - Ultra` to
Log Level.

##### Cloud Monitoring \[ Disabled | **_Enabled_** \]

When Enabled, the driver sends Finite Labs a short report once an hour, and a
report of each error it hits, at most 10 a minute, so problems in the driver can
be found and fixed. Set it to Disabled to send nothing.

A report holds the controller's MAC address and OS version, the driver's name,
version, device ID and DriverCentral license status, how much memory the driver
uses, and the sizes of its largest internal tables. An error report also holds
the error message and where in the driver it happened. Before a message is sent,
anything in it that looks like a password, token, key, network address or email
address is removed.

<!-- #endif -->

### Driver Actions

<!-- #ifndef DRIVERCENTRAL -->

#### Update Drivers

Trigger the driver to update from the latest release on GitHub, regardless of
the current version.

<!-- #endif -->

#### Refresh Thermostats

Re-reads the account and refreshes the discovered thermostats and their
connection bindings.

#### Add Thermostats

Adds a **Schluter Thermostat** driver for every thermostat on the account that
doesn't have one, and binds it. Any Schluter Thermostat drivers already in the
project that aren't bound are used first, and renamed for the thermostat. A new
driver goes in the room whose name is in the thermostat's name as whole words
(e.g. `Master Bathroom` for `Master Bathroom Floor`), or this driver's room when
none is. It shows in every room's Navigators until its **Show Only in This
Room** action is run.

The driver does this by itself for a thermostat the first time it finds it on
the account. A driver you delete is not added back unless you run Add
Thermostats. A project set up before this version keeps the drivers it has, and
gets none added by itself for thermostats it already had.

A driver whose thermostat was removed from the account is renamed with
` - REMOVED FROM SCHLUTER`; copy any programming from it and delete it. If the
thermostat comes back, the next Add Thermostats restores the name.

#### Reconnect

Signs out and logs back in to the Schluter cloud without touching connection
bindings or cached thermostats. Use this to recover from a stuck session without
losing programming.

#### Reset Driver

> ⚠️ This will reset all connection bindings and delete any programming
> associated with them.

Signs out, removes all dynamically created thermostat connections, and signs
back in to rediscover from scratch. Useful if thermostats were added, removed,
or renamed on the account.

<!-- #ifdef DRIVERCENTRAL -->

It also turns Cloud Monitoring back on, as a fresh install has it.

<!-- #endif -->

**Parameters:**

- **Are You Sure?** \[ **_No_** | Yes \] - Confirmation to reset the driver.

<!-- #ifdef DRIVERCENTRAL -->

#### Diagnostics Snapshot

Prints a report in the Lua output, and sends it to Finite Labs only while Cloud
Monitoring is Enabled.

<!-- #endif -->

## Programming Reference

Once signed in, the driver creates one **provider** connection per thermostat on
the account (binding class `SCHLUTER_THERMOSTAT`), named after the thermostat's
room. The driver binds each to a **Schluter Thermostat** companion driver; that
companion exposes the standard Control4 thermostat proxy for programming
(setpoint, mode, schedule, temperature). This account driver has no directly
programmable variables of its own. All thermostat control and feedback is on the
companion.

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
