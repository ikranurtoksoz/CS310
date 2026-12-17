# rules-tests

Automated tests for `../firestore.rules`, run against the Firestore emulator
with `@firebase/rules-unit-testing` and the Node.js built-in test runner.

`firestore.test.cjs` covers user profiles, admin-only writes to `menus` and
`routes`, and the per-user `users/{uid}/favourites/{itemId}` subcollection.

## Requirements

- Java 21 (for the Firestore emulator)
- Node.js and npm
- Firebase CLI (`npm install -g firebase-tools`, or use `npx firebase-tools`)

## Running

From the `survivor_app/` folder (the test reads `firestore.rules` from the
current directory):

```sh
npm --prefix rules-tests ci
firebase emulators:exec --only firestore --project demo-survivor \
  "$(command -v node) --test rules-tests/firestore.test.cjs"
```

The `demo-` project id keeps the emulator offline; no real Firebase project is
touched.
