# CCI Events

Mobile app that generates and manages event tickets with QR codes. Each attendee receives their QR ticket by email and can add it to the Wallet on their phone. Staff use the app to scan tickets and register arrivals at the door.

Published on the App Store (iOS).

## Features

- Generates a unique QR ticket for each attendee
- Sends the QR ticket to the attendee by email
- Lets the attendee add the ticket to their phone Wallet
- Ticket management: create, import and track tickets
- Check-in: staff scan the QR code in the app to register each arrival, which speeds up entry and shortens queues

## How it works

1. An organizer creates or imports the list of attendees.
2. The app generates a QR ticket for each attendee and emails it to them.
3. The attendee opens the email and can add the ticket to their Wallet.
4. At the event, staff scan the QR code with the app and the arrival is registered.

## Tech stack

| Layer | Technology |
| --- | --- |
| App | Flutter, Dart |
| Backend and data | Firebase [Firestore / Cloud Functions - confirm] |
| Tickets | QR codes, email delivery, Wallet passes |

## Getting started

Requirements: Flutter SDK and Xcode.

```bash
flutter pub get
flutter run
```

Firebase configuration files and API keys are not stored in this repository.

## My role

I designed and built the app end to end: the Flutter client, ticket generation and email delivery, the Wallet pass, attendee import, and the check-in screen used by staff.

## Author

Ariel Trochez
GitHub: [ArielJT2000](https://github.com/ArielJT2000)
