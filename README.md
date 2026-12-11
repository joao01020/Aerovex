# Open World Technology Game

[![Continuous Integration](https://github.com/joao01020/Aerovex/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/joao01020/Aerovex/actions/workflows/ci.yml)

**English** | [Português (Brasil)](README.pt-BR.md)

[Changelog](CHANGELOG.md)

> An experimental first-person game focused on technology,
> exploration, drones and simulated cybersecurity operations.

## About

An independent game developed with Godot Engine, exploring
the interaction between physical and digital environments
within an open world.

The project combines drone operations, computer systems,
virtual networks, electronics and interactive missions
into a connected gameplay experience.

Rather than treating technology as a decorative element,
the project explores technology as a core gameplay mechanic.

## Current Features

### World and Exploration

- First-person exploration.
- Procedurally generated urban environment.
- Interactive buildings and environments.
- Night progression system.
- Navigation and mission waypoints.
- Interactive inventory and equipment.

### Drone Systems

- Physics-based drone flight.
- Remote flight control.
- Flight telemetry.
- Drone deployment and recovery.
- Physical collision and damage systems.
- Remote terminal and installed programs.
- Internal storage and virtual file transfer.

### Virtual Computer

- Interactive desktop environment.
- Virtual filesystem.
- File manager and terminal.
- Virtual browser.
- USB device management.
- Messaging and notifications.
- Contracts and financial applications.

### Networks and Cybersecurity

- Simulated wireless networks.
- Virtual routers and servers.
- Signal strength and coverage.
- Virtual web services.
- Authentication and session management.
- Simulated credential discovery.
- Remote network monitoring.

### Surveillance

- Physical security cameras.
- Individual detection ranges and fields of view.
- Independent player and drone exposure.
- Physical line-of-sight checks.
- Security incidents.
- Virtual surveillance recordings.
- Recording download and removal.
- Mission suspension and recovery.

### Missions and Progression

- Interactive contracts.
- Sequential mission objectives.
- Dynamic mission guidance.
- Financial rewards.
- Incident recovery objectives.
- Interactive tutorials.

## Architecture

The project follows a modular architecture, separating
gameplay, simulation, presentation and domain-specific systems.

| Directory | Responsibility |
| --- | --- |
| assets/ | Visual assets and resources |
| scenes/ | Godot scenes and world composition |
| scripts/aircraft/ | Aircraft components |
| scripts/flight/ | Flight mechanics |
| scripts/computer/ | Virtual computer environment |
| scripts/electronics/ | Electronic components |
| scripts/environment/ | Environment generation |
| scripts/finance/ | Financial systems |
| scripts/hacking/ | Simulated cybersecurity operations |
| scripts/interaction/ | World interaction |
| scripts/inventory/ | Equipment management |
| scripts/missions/ | Contracts and mission progression |
| scripts/navigation/ | Maps and navigation |
| scripts/network/ | Virtual network infrastructure |
| scripts/notifications/ | Notification systems |
| scripts/storage/ | Virtual storage and file transfer |
| scripts/surveillance/ | Detection and security incidents |
| scripts/telemetry/ | Flight telemetry |
| scripts/tutorial/ | Interactive learning and guidance |
| scripts/ui/ | User interfaces |
| scripts/world/ | World state and progression |
| hardware/ | Hardware-related development |
| shaders/ | Rendering shaders |
| tests/ | Automated tests |
| docs/ | Project documentation |

## Technologies

- Godot Engine 4.7.2
- GDScript
- Godot 3D physics
- Git
- Linux development environment

## Getting Started

### Requirements

- Godot Engine 4.7.2
- Git

### Running the Project

Clone the repository:

    git clone https://github.com/joao01020/Aerovex.git
    cd Aerovex

Open the project in Godot:

    godot --editor --path .

Run the game:

    godot --path .

## Automated Testing

The project includes automated tests covering its core
systems and gameplay services.

Latest regression results:

- Test suites: 43
- Failed suites: 0
- Reported test failures: 0
- Validation exit status: 0

Run all automated test suites:

    while IFS= read -r test; do
        godot --headless --path . --script "$test" || exit 1
    done < <(find tests -type f -name 'test_*.gd' | sort)

## Development Status

The project is under active experimental development.

Core systems are being implemented, tested and integrated
incrementally. Gameplay mechanics, interfaces and world
design may change throughout development.

Automated test results do not replace manual gameplay
validation.

## Simulation Notice

All cybersecurity operations, credentials, networks,
servers and surveillance recordings are simulated within
the game environment.

The project does not perform attacks against real networks
or external computer systems.

---

Independent development. Built with Godot.
