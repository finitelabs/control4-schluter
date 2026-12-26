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
- Fixed the Schluter Thermostat's Temperature connection being listed under
  Audio/Video in Composer and never sending a reading. It is now a Control
  connection that gives the temperature to another driver. A thermostat already
  in a project gets it with the update, and the old entry goes away when the
  controller next restarts.

<!-- #ifdef OSS -->

- Fixed the Prerelease Update Channel installing an older release when a newer
  beta was out.
- Fixed Update Drivers going back to an older release after Update Channel was
  set to Production.
- Fixed a failed driver update leaving the driver file empty or cut short. The
  old driver file now stays in place.

<!-- #endif -->

### Changed

- Changed choosing Heat while already in Heat to leave a hold in place. Set the
  hold to Off to resume the schedule.
- Changed the Schluter driver to include the Schluter Thermostat driver, so one
  file is installed and updating it updates the thermostats too.

<!-- #ifdef DRIVERCENTRAL -->

## v20261112 - 2026-11-12

### Added

- Added the Schluter and Schluter Thermostat drivers to DriverCentral.

<!-- #endif -->

<!-- #ifndef DRIVERCENTRAL -->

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

<!-- #endif -->
