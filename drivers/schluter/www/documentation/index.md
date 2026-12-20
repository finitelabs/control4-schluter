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

Control [Schluter DITRA-HEAT-E-WiFi and DITRA-HEAT-E-RS1](https://www.schluter.com)
floor-heating thermostats from Control4. Sign in once with the Schluter account,
and the driver adds a Control4 thermostat for each one on it, with its floor
temperature, setpoint, mode and weekly schedule.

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

- Control4 OS 3.3+
- A Schluter account with at least one thermostat set up in its app: the
  [Schluter DITRA-HEAT-E-WiFi app](https://ditra-heat-e-wifi.schluter.com) or
  the [Schluter Smart Thermostat app](https://schluterditraheat.com)
- Internet access from the Control4 controller

# <span style="color:#f78d1f">Included Drivers</span>

## Schluter

The account driver, and the only one you add. It signs in to the Schluter
account and adds a **Schluter Thermostat** driver for each thermostat on it.

**Key features:**

- One sign-in for every thermostat on the account
- Finds the thermostats, then adds, connects and names a driver for each
- Changes made at a DITRA-HEAT-E-WiFi or in its app show as they happen; those
  on a DITRA-HEAT-E-RS1 show within five minutes

## Schluter Thermostat

A Control4 thermostat for one Schluter thermostat.

**Key features:**

- Floor temperature, heat setpoint, and Heat or Off mode
- Until Next and Permanent holds
- The weekly schedule, read and edited from the Control4 scheduling screen
- Floor temperature as a connection for other drivers

# <span style="color:#f78d1f">Compatibility</span>

| Thermostat        | App                        |
| ----------------- | -------------------------- |
| DITRA-HEAT-E-WiFi | Schluter DITRA-HEAT-E-WiFi |
| DITRA-HEAT-E-RS1  | Schluter Smart Thermostat  |

The two apps have separate accounts. For a home with both thermostats, add one
**Schluter** driver for each account.

# <span style="color:#f78d1f">Installer Setup</span>

> ⚠️ Only a **_single_** Schluter driver is required per Schluter account.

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
   remaining trial duration.

1. You can refresh license status by selecting the "DriverCentral Cloud" driver
   in the "System Design" tab and perform the "Check Drivers" action.
   <br><img alt="Check Drivers" src="./images/check-drivers.png" width="300"/>

1. In the [Account Settings](#account-settings), choose the
   [`Schluter App`](#schluter-app--schluter-ditra-heat-e-wifi--schluter-smart-thermostat-)
   your thermostats are set up in, then enter your Schluter email and password.

1. After a few moments the [`Driver Status`](#driver-status-read-only) will
   display `Connected` with the number of thermostats found. If it doesn't,
   [`Login Status`](#login-status-read-only) shows why.

1. The driver adds a **Schluter Thermostat** driver for each thermostat,
   connects it, and names it after the thermostat. Each goes in the room whose
   name is in the thermostat's name, as "Master Bathroom" for "Master Bathroom
   Floor", or in this driver's room when there is none.

1. Move any thermostat that is in the wrong room, then run each one's **Show
   Only in This Room** action. Until you do, it shows in every room.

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
   display `Connected` with the number of thermostats found. If it doesn't,
   [`Login Status`](#login-status-read-only) shows why.

1. The driver adds a **Schluter Thermostat** driver for each thermostat,
   connects it, and names it after the thermostat. Each goes in the room whose
   name is in the thermostat's name, as "Master Bathroom" for "Master Bathroom
   Floor", or in this driver's room when there is none.

1. Move any thermostat that is in the wrong room, then run each one's **Show
   Only in This Room** action. Until you do, it shows in every room.

<!-- #endif -->

The **Schluter Thermostat** driver has its own documentation, which you can open
from Composer Pro.

## Driver Setup

### Driver Properties

#### Cloud Settings

<!-- #ifdef DRIVERCENTRAL -->

##### Cloud Status (read-only)

Displays the DriverCentral cloud license status. Without an active license,
[Driver Status](#driver-status-read-only) reads `No active license` and the
thermostats show offline until a license is active again. The driver stops once
five minutes pass without a license, and connects again as soon as one is
active.

##### Automatic Updates \[ Off | **_On_** \]

Enables or disables automatic driver updates via DriverCentral. Changing it on
the Schluter driver or any Schluter Thermostat driver changes it on all of them.

<!-- #else -->

##### Automatic Updates \[ Off | **_On_** \]

Enables or disables automatic driver updates from GitHub releases.

##### Update Channel \[ **_Production_** | Prerelease \]

Sets the update channel for which releases are considered during automatic
updates from GitHub releases.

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

Displays whether the driver is signed in to the Schluter account. It reads
`Logged In`, or says why it isn't, as `Invalid username or password`.

#### Driver Settings

##### Driver Status (read-only)

Displays the current status of the driver.

<div style="font-size: small">

| Status                                                        | Meaning                                                                                                                                                               |
| ------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `Awaiting credentials`                                        | Enter the [`Email`](#email) and [`Password`](#password).                                                                                                              |
| `Connected (2 thermostats)`                                   | Signed in, with the number of thermostats on the account.                                                                                                             |
| `Not connected`                                               | Schluter refused the email or password. Correct them and the driver signs in again.                                                                                   |
| `Not connected; retrying in 5s`                               | Schluter can't be reached or didn't accept the sign-in. The driver keeps trying. If it stays, check the controller's internet access and that the Schluter app works. |
| `Error retrieving thermostats`                                | Signed in, but the thermostats couldn't be read. The driver tries again within five minutes, or run [Refresh Thermostats](#refresh-thermostats).                      |
| `Adding thermostat 1 of 2...`                                 | The driver is adding the **Schluter Thermostat** drivers.                                                                                                             |
| `Load the Schluter Thermostat driver on the controller first` | The controller couldn't add the driver. Install `schluter_thermostat.c4z` from the same download, then run [Add Thermostats](#add-thermostats).                       |
| `1 thermostat(s) got no driver`                               | Run [Add Thermostats](#add-thermostats) again.                                                                                                                        |

</div>

<!-- #ifdef DRIVERCENTRAL -->

Without an active license, Driver Status reads `No active license`; see
[Cloud Status](#cloud-status-read-only).

<!-- #endif -->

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

Sets the logging mode. Default is `Off`. It goes back to `Off` after 3 hours.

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

Reads the account now, and adds a driver for any new thermostat on it.

#### Add Thermostats

Adds and connects a **Schluter Thermostat** driver for every thermostat that
doesn't have one. It uses any unconnected Schluter Thermostat driver in the
project first, and renames it for the thermostat.

Use it to bring back a driver you deleted. A new thermostat on the account gets
its driver without it.

It also adds ` - REMOVED FROM SCHLUTER` to the name of a driver whose thermostat
is no longer on the account. Copy any programming you need from it, then delete
it. If the thermostat comes back, running this again restores the name.

#### Reconnect

Signs out of Schluter and back in. Your thermostats, connections and programming
stay as they are.

#### Reset Driver

> ⚠️ This will reset all connection bindings and delete any programming
> associated with them.

Disconnects every thermostat, signs in again, and sets them up from the start.
It reuses the Schluter Thermostat drivers in the project, but one can end up on
a different thermostat and take its name. Check each one's room and programming
afterward.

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

Program each thermostat from its **Schluter Thermostat** driver, as you would
any Control4 thermostat. The Schluter driver has no events, commands or
variables of its own.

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
