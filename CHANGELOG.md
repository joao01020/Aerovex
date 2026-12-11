# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## Versioning

The project uses an experimental versioning convention:

- `genesis`: the original project foundation.
- `build.N`: subsequent development milestones.
- `Unreleased`: changes not yet included in a tagged version.

## [Unreleased]

### Added

#### Player and world interaction

- First-person player controller.
- Integrated player and drone control modes.
- Drone arming, landing, collection and deployment.
- Player inventory and equipment selection.
- Interactive player residence.
- Reusable object interaction system.
- Interactive residential lighting.

#### Virtual computer

- Interactive personal computer and desktop environment.
- Virtual filesystem and command terminal.
- Virtual browser and network access.
- File manager and virtual device management.
- Contract management application.
- Messaging and notification systems.
- Virtual USB connectivity and file transfer.

#### Missions and progression

- Centralized mission management.
- Mission lifecycle and objective dependencies.
- Night reconnaissance contract.
- Interactive mission tutorial.
- Mission rewards and financial progression.
- Contract suspension and resumption.
- Security incident recovery objectives.

#### Navigation

- Procedural city map data.
- Road and aerial navigation.
- Mission waypoints.
- Persistent circular vector minimap.
- Dynamic mission guidance.

#### Environment

- Reusable office workstations and server racks.
- Modular glass partitions and ceiling structures.
- Office lighting, furniture and decorations.
- Reusable physical security cameras.

#### Virtual networks

- Virtual network device infrastructure.
- Wireless routers and signal coverage.
- Virtual servers and remote storage.
- Centralized network registry.
- Corporate network infrastructure.
- Simulated network monitoring and credential capture.
- Virtual web server registry.
- Authentication and session management.
- Simulated credential discovery application.

#### Surveillance and security incidents

- Physical camera integration.
- Individual camera detection ranges and fields of view.
- Independent player and drone exposure tracking.
- Physical line-of-sight verification.
- Surveillance indicators on the minimap.
- Security incident lifecycle.
- Virtual surveillance recordings.
- Surveillance management dashboard.
- Recording download and removal.
- Mission recovery after incident resolution.

#### Documentation

- Project overview and technical architecture.
- Development and execution instructions.
- Automated testing instructions.
- English and Brazilian Portuguese README files.
- Project changelog.

### Changed

- Redesigned the virtual desktop interface.
- Expanded virtual filesystem operations.
- Redesigned the flight HUD.
- Integrated navigation with player and drone control.
- Changed the initial world state to nighttime.
- Extended mission interfaces to support security incidents.
- Improved drone recovery and tutorial synchronization.

### Infrastructure

- Added continuous integration using GitHub Actions.
- Added a reusable automated validation script.
- Added automatic test suite discovery.
- Added project import and headless startup validation.
- Pinned external actions to immutable commit hashes.
- Added SHA-256 verification for the Godot binary.
- Added automated validation log artifacts.
- Added continuous integration status badges.
- Added cross-platform continuous integration for Linux, Windows and macOS.
- Added a portable Python test runner using the standard library.
- Added a centralized Godot installer with platform-specific SHA-256 verification.
- Preserved compatibility with the existing Bash test runner interface.
- Added independent validation jobs and log artifacts for each platform.
- Validated all three operating systems through GitHub Actions.

### Testing

- Expanded automated coverage across gameplay systems.
- Added mission suspension and recovery tests.
- Added virtual web service and authentication tests.
- Added simulated credential discovery tests.
- Added recording storage and messaging tests.
- Added surveillance detection and security incident tests.
- Validated all 43 automated test suites.
- Validated headless startup with Godot Engine 4.7.2.

## [0.1.0-genesis] - 2026-12-10

Initial experimental foundation of the project.

### Added

#### Flight simulation

- Initial 3D drone flight prototype.
- Assisted flight controls.
- Advanced assisted flight physics.
- Third-person follow camera.
- First-person view camera and camera switching.
- Stabilized virtual camera gimbal.
- Flight HUD and telemetry.
- Detailed AX-01 drone model.
- Aircraft damage and component failure simulation.
- Crash simulation and camera synchronization.

#### Procedural environment

- Procedural city generation.
- Distinct urban districts.
- Procedural terrain and hills.
- Procedural communication tower.
- Improved building architecture.
- Procedural glass reflections.
- Atmospheric environment.
- Dynamic day-night cycle.
- Street lighting.

#### Project foundation

- Initial Godot project structure.
- Version-controlled development history.
- Foundation for subsequent gameplay systems.

### Performance

- Optimized procedural city rendering.
- Disabled expensive real-time shadows.

[Unreleased]: https://github.com/joao01020/Aerovex/compare/v0.1.0-genesis...main
[0.1.0-genesis]: https://github.com/joao01020/Aerovex/tree/v0.1.0-genesis
