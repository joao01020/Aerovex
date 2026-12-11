# Contributing

English | [Português](CONTRIBUTING.pt-BR.md)

Contributions, bug reports, suggestions and technical discussions
are welcome.

## Development Workflow

The main branch is protected and represents the validated state
of the project.

All changes must be developed in separate branches and integrated
through pull requests.

### Branch Naming

Use descriptive branch names:

- `feature/` - New functionality.
- `fix/` - Bug fixes.
- `refactor/` - Internal improvements.
- `docs/` - Documentation.
- `test/` - Automated tests.
- `ci/` - Continuous integration.
- `chore/` - Maintenance.

## Local Validation

Run the automated validation before submitting changes:

    python3 tools/ci/run_tests.py

The Bash compatibility interface is also available:

    bash tools/ci/run_tests.sh

Validation includes:

- Project import.
- Automatic test suite discovery.
- Automated test execution.
- Headless project startup.
- Error detection and execution timeouts.

## Continuous Integration

Every pull request must pass automated validation on:

- Linux.
- Windows.
- macOS.

The CI infrastructure verifies the Godot version and the SHA-256
checksum of the downloaded engine archive.

Validation logs are published independently for each platform.

## Pull Requests

Before submitting a pull request:

1. Keep changes focused on a specific purpose.
2. Synchronize the development branch with main.
3. Run the automated validation locally.
4. Check for merge conflicts.
5. Describe the changes and their motivation.
6. Document relevant changes in CHANGELOG.md.
7. Resolve all review discussions.

All required CI checks must pass before integration.

## Code Guidelines

- Use English for source files, identifiers and code comments.
- Keep player-facing text in Portuguese.
- Follow the existing project architecture.
- Avoid unrelated changes.
- Preserve existing functionality.
- Add automated tests when introducing new behavior.
- Do not commit credentials, secrets or generated files.

## Main Branch Protection

Direct pushes to main are restricted.

Force pushes and branch deletion are prohibited.

Branch protection applies to all contributors, including
repository administrators.

Human approval is not currently mandatory, but automated
validation is required.

## Commit Messages

Use clear and descriptive commit messages in English.

Examples:

    feat: implement new navigation system
    fix: resolve drone recovery issue
    test: expand mission validation
    docs: update contribution guidelines
    ci: improve automated validation

## Reporting Issues

Include relevant information when reporting a problem:

- Operating system.
- Godot version.
- Steps to reproduce.
- Expected behavior.
- Actual behavior.
- Relevant logs or screenshots.

Keep discussions constructive and focused on improving the project.
