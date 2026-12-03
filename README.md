# Delivery Distribution Center

An early-stage Flutter project for managing a delivery distribution center, with an admin dashboard for the center owner and driver-facing screens for handling deliveries.

## Project status

**Work in progress. Not ready for production use.**

The project is unfinished. Some workflows are only partly connected to the database, some features use mock repositories, and known errors still need review and fixes.

All current sample names, phone numbers, locations, order amounts and other records are fictional testing data. They do not represent real customers, drivers or transactions.

## Preview

Screenshots of the web build running locally with fictional demo data. The first image is a mockup that frames the real screens in phone outlines; the rest are real screenshots.

![Delivery app mockup](docs/screenshots/delivery_mockup.jpg)

| Role selection | Driver login |
| --- | --- |
| ![Role selection](docs/screenshots/role_selection.jpg) | ![Driver login](docs/screenshots/driver_login.jpg) |

| Admin dashboard | Driver dashboard |
| --- | --- |
| ![Admin dashboard](docs/screenshots/admin_dashboard.jpg) | ![Driver dashboard](docs/screenshots/driver_dashboard.jpg) |

## Intended users

- **Center owner / admin:** manage drivers, orders, assignments and delivery operations from a dashboard.
- **Drivers:** view assigned orders, customer and delivery details, find delivery locations and update delivery progress.

## Current codebase

The source includes work on:

- Admin and driver navigation and screens.
- Orders, driver records and delivery assignments.
- Maps, location handling and route-related services.
- Shifts, service areas and distribution hubs.
- Notifications and synchronization services.
- Firebase Authentication and Cloud Firestore integration.
- Unit and widget tests.

These describe code present in the repository, not a guarantee that every workflow is complete or works end to end. Service areas and distribution hubs currently use mock repositories. Other parts also contain development fallbacks and sample data.

## Main technologies

Flutter and Dart, Provider, GetIt, Firebase Authentication, Cloud Firestore, Firebase Messaging, Geolocator and HTTP-based services.

## Repository layout

```text
lib/
  core/       Shared services, dependency injection and utilities
  features/   Feature screens, state, models and repositories
  main.dart   Application entry point

test/
  unit/       Unit tests
  widget_test.dart

tool/
  seed_firestore.dart
```

## Development setup

This repository currently requires Dart `^3.13.7`. The committed dependency lockfile requires Flutter `>=3.47.0`. Use a compatible Flutter SDK.

Before running the app:

1. Review the Firebase configuration and use a separate development project or Firebase Emulator Suite configuration.
2. Replace or disable embedded demo login values and relay settings. Do not use shared demo credentials to protect real accounts.
3. Review database access rules and the authorization of synchronization events before connecting any real data.
4. Check the dependencies and platform configuration for the target device.

After configuring an isolated development environment:

```bash
flutter pub get
flutter analyze
flutter test
```

A successful analysis, test run or build has not yet been verified for this uploaded version.

## Important development limitations

- Some screens and workflows are unfinished or have known errors.
- Database integration is incomplete; mock data and development fallbacks remain.
- Driver and order repositories can seed sample records when configured collections are empty. Do not run against a live database without reviewing this behavior.
- Synchronization and authentication need further security review before real use.
- Android release signing and application identifiers still need release configuration.
- A demo walkthrough will be added after the reviewed workflows are working reliably.

## Next steps

Finish and verify the main admin and driver flows, separate demo configuration from real services, strengthen authorization and database rules, run the tests and build, and document a reproducible demo using fictional data only.
