<!-- Copyright 2026 Finite Labs, LLC. Licensed under the GNU AGPL-3.0. -->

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
   display `Connected` with the number of thermostats found. If it fails, set
   the [`Log Mode`](#log-mode--off--print--log--print-and-log-) property to
   `Print` and re-enter the credentials, then check the Lua output window for
   details.

1. The driver then adds a "Schluter Thermostat" driver for each thermostat on
   the account, binds it, names it after the thermostat, and puts it in the room
   its name names. Each one shows in every room's Navigators until you run its
   **Show Only in This Room** action. [Add Thermostats](#add-thermostats) does
   the same on demand.

Each companion driver includes its own documentation accessible from within
Composer Pro. Refer to the **Schluter Thermostat** driver documentation for its
property, connection, and programming reference.

## Driver Setup

### Driver Properties

#### Cloud Settings

##### Automatic Updates \[ Off | **_On_** \]

Enables or disables automatic driver updates from GitHub releases.

##### Update Channel \[ **_Production_** | Prerelease \]

Sets the update channel considered during automatic updates from GitHub
releases.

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

##### Log Level \[ 0 - Fatal | 1 - Error | 2 - Warning | **_3 - Info_** | 4 - Debug | 5 - Trace | 6 - Ultra \]

Sets the logging level. Default is `3 - Info`.

##### Log Mode \[ **_Off_** | Print | Log | Print and Log \]

Sets the logging mode. Default is `Off`.

### Driver Actions

#### Update Drivers

Trigger the driver to update from the latest release on GitHub, regardless of
the current version.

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

**Parameters:**

- **Are You Sure?** \[ **_No_** | Yes \] - Confirmation to reset the driver.

## Programming Reference

Once signed in, the driver creates one **provider** connection per thermostat on
the account (binding class `SCHLUTER_THERMOSTAT`), named after the thermostat's
room. The driver binds each to a **Schluter Thermostat** companion driver; that
companion exposes the standard Control4 thermostat proxy for programming
(setpoint, mode, schedule, temperature). This account driver has no directly
programmable variables of its own. All thermostat control and feedback is on the
companion.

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

- Added setting up thermostats by itself: a thermostat found on the account for
  the first time gets its Schluter Thermostat driver, bound and in the room its
  name names, with nothing to add by hand. A driver you delete isn't added back
  unless you run the new Add Thermostats action, and an existing project gets
  nothing added by the update.
- Added an Add Thermostats action, which gives every thermostat on the account a
  Schluter Thermostat driver, and marks the driver of a thermostat removed from
  the account.
- Added a Show Only in This Room action to the Schluter Thermostat, which keeps
  it to the room it is in.
- Added support for the DITRA-HEAT-E-RS1 Smart Thermostat. Set the new Schluter
  App property to Schluter Smart Thermostat. Earlier versions listed the RS1 as
  supported but could not sign in to its account.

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
