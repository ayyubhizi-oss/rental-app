# Rental marketplace

**Flutter · Dart · Firebase Authentication · Cloud Firestore · Cloud Functions · Node.js**

Renters can search listings on a map, narrow results with filters and message owners. Owners can manage listings and respond to booking requests. The main engineering challenge is keeping availability consistent when two people request the same dates.

## How booking confirmation works

```mermaid
flowchart LR
    A[Booking request] --> B{Check dates again}
    B -->|Overlap| C[Reject conflicting dates]
    B -->|Available| D{Payment method}
    D -->|Online| E[Awaiting payment]
    D -->|Cash| F[Confirmed]
```

The [booking functions](functions/rentals.js) check date ranges when a request is created and again when it is confirmed. The second check runs inside a Firestore transaction. A listing may have become unavailable while the owner was reviewing the request.

The [domain module](functions/domain.js) separates pricing, fees and overlap rules from database operations. Booking status and payment status are distinct. A confirmed cash reservation can still have payment pending.

## Explore the implementation

| Area | Entry point |
| --- | --- |
| Discovery | [Map](lib/features/home/map_screen.dart) and [listing filters](lib/features/home/filter/listing_filter.dart) |
| Listing management | [Listing editor](lib/features/listings/editing_page.dart) and [details](lib/features/listings/detailpage.dart) |
| Messaging | [Chat repository](lib/features/chat/chat_repository.dart) |
| Backend | [Function entry point](functions/index.js), [Firestore rules](firestore.rules) and [indexes](firestore.indexes.json) |

## Development setup

Use Flutter with Dart compatible with `^3.8.1`, Node.js 20 and the FlutterFire CLI. From the repository root, install the app and function dependencies and select a development Firebase project.

```sh
flutter pub get
npm install --prefix functions
flutterfire configure
```

Generate `lib/firebase_options.dart`, enable the required authentication providers and configure Firestore, Storage and the callable functions. Review notification and advertising identifiers for your own environment. Run `flutter analyze` and then `flutter run` with a connected device.

## Suggested acceptance check

Use two test accounts to request overlapping dates for one listing. Confirm one request and attempt to confirm the other. The second confirmation should fail. Repeat with non-overlapping dates to check the success path.

This is a manual test scenario. The app build, deployed functions and payment processing have not been verified together in this export.

Platform identifiers and service configuration are omitted or replaced with placeholders. Configure your own project before building.
