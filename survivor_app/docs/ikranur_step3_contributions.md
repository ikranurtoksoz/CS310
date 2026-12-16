# Step 3 Contributions – Ikranur Toksoz

## Firebase Infrastructure
- Configured Firebase for Android, Web and iOS.
- Integrated Firebase Authentication and Cloud Firestore.
- Configured application-wide authentication state management.

## Authentication
- Implemented login, registration, logout and password reset.
- Implemented AuthRepository, AuthProvider and AuthGate.
- Integrated Firestore user profiles.
- Implemented user and admin role separation.
- Removed demo authentication and role switching.

## Security
- Implemented Firestore security rules.
- Protected user profiles against unauthorized access.
- Prevented unauthorized privilege escalation.
- Restricted menu and route writes to administrators.
- Added 16 automated Firestore security tests.

## Validation Results
- Flutter analyze: No issues found.
- Flutter automated tests: 35/35 passed, including 12 AuthProvider unit tests.
- Firestore security tests: 16/16 passed.
- Total automated tests: 51 passed.
- iOS simulator build and launch: Successful.
- Web authentication flow: Manually verified.
- Password reset request, email delivery, password change and login with the new password: Verified.

## Reproducing Tests
Run from survivor_app:

flutter analyze
flutter test
npm --prefix rules-tests ci

firebase emulators:exec --only firestore --project demo-survivor "$(command -v node) --test rules-tests/firestore.test.cjs"

Firestore emulator testing requires Java 21, Node.js and Firebase CLI.

## Remaining Verification
- Manual authentication flow on iOS remains unverified because the Simulator GUI could not be opened.
- Final integration with teammates' Firestore favorites schema.
- Existing admin widget test tap warnings.
