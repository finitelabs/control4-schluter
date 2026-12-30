<!-- Copyright 2026 Finite Labs, LLC. Licensed under the GNU AGPL-3.0. -->

<img alt="Schluter" src="./images/header.png" width="500"/>

______________________________________________________________________

# <span style="color:#f78d1f">Overview</span>

> DISCLAIMER: This software is neither affiliated with nor endorsed by either
> Control4 or Schluter-Systems.

Control
[Schluter DITRA-HEAT-E-WiFi and DITRA-HEAT-E-RS1](https://www.schluter.com)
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
  - [Driver Installation](#driver-installation)
  - [Driver Setup](#driver-setup)
    - [Driver Properties](#driver-properties)
      - [Cloud Settings](#cloud-settings)
      - [Account Settings](#account-settings)
      - [Driver Settings](#driver-settings)
    - [Driver Actions](#driver-actions)
  - [Programming Reference](#programming-reference)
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

## Driver Installation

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

The **Schluter Thermostat** driver has its own documentation, which you can open
from Composer Pro.

## Driver Setup

### Driver Properties

#### Cloud Settings

##### Automatic Updates \[ Off | **_On_** \]

Enables or disables automatic driver updates from GitHub releases.

##### Update Channel \[ **_Production_** | Prerelease \]

Sets the update channel for which releases are considered during automatic
updates from GitHub releases.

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

##### Driver Version (read-only)

Displays the current version of the driver.

##### Log Level \[ 0 - Fatal | 1 - Error | 2 - Warning | **_3 - Info_** | 4 - Debug | 5 - Trace | 6 - Ultra \]

Sets the logging level. Default is `3 - Info`.

##### Log Mode \[ **_Off_** | Print | Log | Print and Log \]

Sets the logging mode. Default is `Off`. It goes back to `Off` after 3 hours.

### Driver Actions

#### Update Drivers

Trigger the driver to update from the latest release on GitHub, regardless of
the current version.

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

**Parameters:**

- **Are You Sure?** \[ **_No_** | Yes \] - Confirmation to reset the driver.

## Programming Reference

Program each thermostat from its **Schluter Thermostat** driver, as you would
any Control4 thermostat. The Schluter driver has no events, commands or
variables of its own.

# <span style="color:#f78d1f">Support</span>

If you have any questions or issues integrating this driver with Control4, you
can file an issue on GitHub:

https://github.com/finitelabs/control4-schluter/issues/new

<a href="https://www.buymeacoffee.com/derek.miller" target="_blank"><img src="https://cdn.buymeacoffee.com/buttons/v2/default-yellow.png" alt="Buy Me A Coffee" style="height: 60px !important;width: 217px !important;" ></a>

# <span style="color:#f78d1f">Changelog</span>

<!--
Template for a new release entry (copy below the heading, fill in, uncomment):

## v[Version] - YYYY-MM-DD

### Added
- Added

### Fixed
- Fixed

### Changed
- Changed

### Removed
- Removed
-->

## Unreleased

### Added

- Added support for the DITRA-HEAT-E-RS1 Smart Thermostat. Set the new Schluter
  App property to Schluter Smart Thermostat.

## v20261229 - 2026-12-29

### Added

- Added automatic setup of thermostats, so each new one on the account gets its
  Schluter Thermostat driver, connected, named and in the room its name names.
  One you delete isn't added back, and updating an existing project adds none.
- Added the Add Thermostats action, which adds a driver for every thermostat
  that has none and marks the driver of one removed from the account.
- Added the Show Only in This Room action to the Schluter Thermostat, which
  hides it in every other room.

### Fixed

- Fixed a Schluter thermostat set to Celsius in a Fahrenheit project switching
  back to Fahrenheit after a driver update or a controller restart. The
  thermostat now keeps the scale chosen in Navigator.
- Fixed a schedule edit jumping back to its old value in the Control4 schedule
  editor until Schluter applied it.
- Fixed saving an unchanged schedule entry in a Celsius project rounding its
  half-degree setpoint to a whole degree.
- Fixed a mode or setpoint change made soon after a schedule edit putting the
  old schedule back.
- Fixed a Schluter Thermostat connected to another thermostat showing the last
  one's readings until the new one reported its own, and sending a change made
  within a minute to the last one.
- Fixed the Schluter Thermostat's Temperature connection, which was listed under
  Audio/Video in Composer and never sent a reading. The old entry goes away when
  the controller next restarts.
- Fixed the Prerelease Update Channel installing an older release when a newer
  beta was out.
- Fixed Update Drivers going back to an older release after Update Channel was
  set to Production.
- Fixed a failed driver update leaving the driver file empty or cut short. The
  old driver file now stays in place.

### Changed

- Changed choosing Heat while already in Heat to leave a hold in place. Set the
  hold to Off to resume the schedule.
- Changed the Schluter driver to include the Schluter Thermostat driver, so one
  file is installed and updating it updates the thermostats too.

## v20261112 - 2026-11-12

### Fixed

- Fixed the Schluter account signing in again every few seconds while Schluter
  refuses its new sessions.

## v20261111 - 2026-11-11

### Fixed

- Fixed the Schluter account's session ID showing in plain text in the Trace
  log.

## v20261025 - 2026-10-25

### Fixed

- Fixed the driver reporting "Error retrieving thermostats" when a periodic
  account refresh timed out, even though the thermostat was still connected and
  reporting live.
- Fixed the thermostat always using Fahrenheit. It now follows the scale the
  thermostat is set to, or the project's, and picks up a change made in
  Navigator at once.
- Fixed the thermostat telling Control4 its scale could not be changed while
  still acting on the change, so the Celsius and Fahrenheit choice is now
  offered.
- Fixed the thermostat showing a temperature or setpoint of "nil" when the cloud
  sent an update that did not include one. The last known reading is kept until
  a real one arrives.
- Fixed the whole weekly schedule disappearing from the Control4 schedule
  editor, or an edit failing partway through, when one entry had no usable
  temperature.
- Fixed the setpoint up and down buttons doing nothing but logging an error
  after an update that carried no setpoint.
- Fixed turning the thermostat off or back to heat from the Control4 app doing
  nothing.
- Fixed a setpoint chosen in a Fahrenheit project being rounded to a whole
  degree Celsius, so 85 °F was set as 84 °F.
- Fixed a setpoint changed during a temporary or permanent hold jumping back to
  the old value in the Control4 app, and not being sent again when Schluter
  missed it.
- Fixed an automatic update sometimes leaving companion drivers on the previous
  version until the next update, which could make them stop responding in the
  meantime.

## v20260816 - 2026-08-16

### Added

- Added the Schluter and Schluter Thermostat drivers.
- Added control for Schluter DITRA-HEAT WiFi floor-heating thermostats. An
  account driver connects to your Schluter account and adds a thermostat
  companion driver for each thermostat it finds.
- Added native Control4 thermostat control of floor temperature, heat setpoint
  and Heat or Off mode.
- Added the full weekly heating schedule, read and edited from the standard
  Control4 scheduling interface.
- Added Until Next and Permanent hold options.
- Added floor temperature as a temperature-value connection for other drivers.
- Added automatic driver updates via GitHub or DriverCentral.
