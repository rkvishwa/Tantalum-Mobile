# Contributing to Tantalum Mobile

First off, thank you for considering contributing to Tantalum Mobile! It's people like you that make open-source software such a great community to learn, inspire, and create.

## Code of Conduct

By participating in this project, you are expected to uphold our Code of Conduct. Please be respectful, welcoming, and constructive in all your interactions.

## How Can I Contribute?

### Reporting Bugs

Before creating bug reports, please check the issue tracker to see if the problem has already been reported. When you are creating a bug report, please include as many details as possible:

*   **Use a clear and descriptive title** for the issue to identify the problem.
*   **Describe the exact steps** to reproduce the problem.
*   **Provide specific examples** to demonstrate the steps.
*   **Describe the behavior you observed after following the steps** and point out what exactly is the problem with that behavior.
*   **Explain which behavior you expected to see instead and why.**
*   **Include your environment details** (OS, Flutter version, Device model, Android version).

### Suggesting Enhancements

Enhancement suggestions are tracked as GitHub issues. When creating an enhancement suggestion, please:

*   **Use a clear and descriptive title** for the issue.
*   **Provide a step-by-step description of the suggested enhancement.**
*   **Provide specific examples** to demonstrate the steps.
*   **Describe the current behavior** and **explain which behavior you expected to see instead.**
*   **Explain why this enhancement would be useful** to most Tantalum users.

### Pull Requests

We welcome pull requests! To ensure a smooth review process:

1.  **Fork the repo** and create your branch from `main`.
2.  If you've added code that should be tested, **add tests**.
3.  If you've changed APIs or UI behaviors, **update the documentation**.
4.  Ensure the test suite passes (`flutter test`).
5.  Make sure your code lints correctly (`flutter analyze`).
6.  Issue that pull request!

## Local Development Setup

To set up the project locally:

1.  Ensure you have [Flutter SDK](https://flutter.dev/docs/get-started/install) installed (minimum `^3.11.0`).
2.  Clone your fork: `git clone https://github.com/<your-username>/tantalum-mobile.git`
3.  Run `flutter pub get` to fetch dependencies.
4.  Check `README.md` for the necessary `--dart-define` arguments to pass when running or building the app.

## Styleguide

*   Follow standard [Dart conventions and guidelines](https://dart.dev/guides/language/effective-dart).
*   Use `flutter format` to keep code styling consistent.
*   Keep logic classes separate from UI widgets (see `ARCHITECTURE.md` for more info).

Thank you for your contributions!
