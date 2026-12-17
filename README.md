# SUrvivor

SUrvivor is a Flutter-based mobile application designed to simplify daily life at Sabancı University by bringing campus transportation and dining information together in one place.

The application allows students, faculty, and staff to access shuttle schedules, upcoming departures, campus menus, and prices through a single, user-friendly interface.

## Getting Started 

**Tested Flutter version:** 3.47.7 (stable) · Dart 3.13.5 (requires Dart ^3.13.5)

```bash
git clone https://github.com/ikranurtoksoz/CS310.git
cd CS310/survivor_app
flutter pub get
flutter run            # pick a connected device / emulator
# or, in the browser:
flutter run -d chrome
```

The app starts with a splash screen, then Welcome → Log In / Sign Up → main screens. Authentication uses Firebase Authentication with user profiles and role-based access.

The application integrates Cloud Firestore, external transportation data sources and local caching. Internet access is required for live data retrieval and cloud synchronization.

Run the tests with `flutter test`.

### Project structure

```
survivor_app/lib/
├── main.dart               app entry, routes
├── theme/app_theme.dart    shared palette, typography, widgets (BrandMark, GradientBackground)
├── models/                 Meal, FavouriteItem, TransportRoute
├── data/                   mock menu and transport data, Wikipedia titles for dish photos
├── services/               FavouritesStore (meals), FavoriteService (routes), MealImageService
├── utils/                  departures (next-departure and countdown helpers)
├── widgets/                MealCard, MealThumb, InfoCard / SettingRow / ActionButton
└── screens/                splash, welcome, login, signup, forgot_password,
                            main_shell (bottom navigation, 5 tabs), home, transport,
                            route_detail, menus, favourites, profile, admin_update
```

### Design system

All screens share one theme (`AppTheme`). Use its constants instead of hard-coded colours:

| Token | Hex | Use |
|---|---|---|
| `AppTheme.primaryColor` | `#20345C` Sabancı Navy | app bars, titles, primary buttons |
| `AppTheme.accent` | `#E8A6BD` Sakura Pink | selected chips, nav indicator, favourites |
| `AppTheme.accentStrong` | `#DB7FA0` | pink text/icons, focused inputs |
| `AppTheme.highlight` | `#F7DCE6` Petal Blush | soft highlights, gradients |
| `AppTheme.backgroundColor` | `#FDF7FA` Soft Ivory | page background |
| `AppTheme.coolGray` | `#A9ADBA` | inactive icons |
| `AppTheme.textSecondary` | `#7D8298` Muted Slate | secondary text |


### Team workflow

- One branch per member (`feature/auth`, `feature/transport`, `feature/dining-favourites`, `feature/home-profile-admin-v2`); changes reach `main` through pull requests.
- After pulling, run `flutter pub get` to install project dependencies.
- Conventional Commits (`feat(dining): …`, `style(theme): …`).

## Features

### Campus Transportation
- View shuttle and KM18 schedules, routes, and fares.
- Check upcoming departures based on the current time.
- Filter schedules by day, origin, destination and departure time.
- Save favourite routes for quick access.
- Create, update and cancel departure reminders.
- View active KM18 service announcements.

### Campus Dining
- Browse daily menus from Yemekhane, Küçükev, and Piazza.
- View meal options and prices.
- Search for specific menu items.
- Save favourite meals.

### User Accounts and Personalization
- Secure login using Firebase Authentication.
- User profiles and preferences.
- User-specific favourites with Firestore synchronization and local caching.

### Data Management
- Admin interface for updating schedules and menus.
- Centralized data storage using Cloud Firestore.
- Data collection from publicly available sources where possible.
- Manual data entry when automated collection is unavailable.
- Last-updated timestamps for schedules and menus.
- Local caching for offline access to previously loaded information.

## Technology Stack

| Technology | Purpose |
|---|---|
| Flutter | Cross-platform mobile development |
| Dart | Application programming language |
| Firebase Authentication | User authentication |
| Cloud Firestore | Database management |
| Local Storage | Favourites and cached data |
| Python | Data collection and processing |

## Data Sources

SUrvivor aims to integrate transportation and dining information from available university and public sources.

| Data | Source | Approach |
|---|---|---|
| Shuttle schedules | Sabanci University official website | Schedule extraction and Firestore storage |
| KM18 schedules | Third-party IETT data API | Automated schedule retrieval |
| Yemekhane menus | University sources | Publicly available information or manual updates |
| Küçükev and Piazza menus | Restaurant websites and campus sources | Website data collection where possible or manual updates |

Firestore stores shuttle schedules, transportation fares, user profiles and favourites. KM18 schedules and announcements are retrieved through an external API.

## Transportation Implementation - Step 3

### Shuttle and KM18

- Official university shuttle schedule extraction.
- Firestore-backed shuttle schedules and transportation fares.
- Live KM18 schedule retrieval through a third-party IETT data API.
- Separate weekday, Saturday and Sunday schedules.
- Origin, destination and departure time filters.
- Next-departure calculations and route detail views.
- Shared transportation state across screens.

Official shuttle source:

https://www.sabanciuniv.edu/tr/kampus-shuttle-seferleri

Data preparation and import tools are documented in
[survivor_app/tools/README.md](survivor_app/tools/README.md).

### Route Favourites

Route favourites are stored in the authenticated user's Firestore
users/{uid} document under the favourites.routes field.

The implementation supports local caching, cloud synchronization,
adding and removing routes, and persistence across login sessions.

### KM18 Service Announcements

API endpoint:

https://iettapi.pcislocked.net/v1/routes/KM18/announcements

- Loading, empty, error and populated states.
- Manual announcement refresh.
- Announcement card on the KM18 transportation screen.
- Conditional announcement card in Favourites when KM18 is saved.

The API is a third-party service. An empty response does not guarantee
that no disruptions exist. Actual cancellation coverage has not been
verified using a live cancellation event.

Shuttle cancellation alerts and background disruption push
notifications are not currently implemented.

### Departure Reminders

- Reminders for upcoming departures on the current day.
- Five, ten and fifteen-minute reminder intervals.
- Reminder creation, update and cancellation.
- Istanbul timezone-based time calculation.
- User-specific reminder identifiers.
- Account-change reminder cleanup.

Android and iOS use Flutter Local Notifications.

Android requires compile SDK 37, AGP 9.1.1 or compatible newer
tooling, Java 17 or compatible tooling, core library desugaring,
notification permissions and exact alarm permission.

Web uses in-app timers and a shared ScaffoldMessenger.

Web reminders require the application to remain open. Closing or
refreshing the page clears pending web reminders. Background browser
tabs may delay timer execution.

### Transportation Test Results

| Test category | Result |
|---|---|
| Transportation manual functional checks | 10/10 passed |
| Announcement automated tests | 26/26 passed |
| Reminder calculation and identity tests | 20/20 passed |
| Reminder manual functional checks | 10/10 passed |
| Chrome timed reminder delivery | Passed |
| iOS simulator foreground reminder delivery | Passed |
| Final integrated application manual checks | 10/10 passed |
| Firestore route favourite persistence | Passed |
| Conditional favourite announcement card | Passed |
| Full application test suite | 222 passed, 0 failed |
| Static analysis | 0 errors, 0 warnings, 10 info |

The previously failing admin submission confirmation widget test now passes.

All 12 authentication unit tests pass, including reminder cleanup invocation on logout. A pre-existing favourite initialization diagnostic remains in the authentication test environment.

### Running Transportation Tests

Run the following commands from the survivor_app directory:

- flutter test test/transport_announcement_test.dart
- flutter test test/announcement_provider_widget_test.dart
- flutter test test/transport_reminder_service_test.dart
- flutter test test/route_favorites_repository_test.dart
- flutter test test/favorite_service_cloud_test.dart
- flutter test
- flutter analyze

### Known Limitations

- iOS foreground reminder delivery was verified on the simulator.
- Android native and iOS background reminder delivery remain unverified.
- Android build verification is pending SDK 37 installation and
  resolution of the local Gradle environment issue.
- The iOS transportation screen background fix was verified on the simulator.
- Rapid account-switching edge cases require additional validation.

## Future Improvements

- Weekly dining menus
- Dormitory cleaning schedules
- Turkish and English language support

## Target Users

SUrvivor is designed for the Sabancı University community, including:

- Commuting students who regularly use campus transportation.
- Dormitory students who want quick access to dining information.
- Faculty and staff who need transportation and dining updates.

## Development Team

This project is developed as part of the **CS310 - Mobile Application Development** course at Sabancı University.

**Group 12**

| Team Member | Student ID |
|---|---|
| Zeynep Altundal | 31978 |
| Asude Betül Öztürk | 34170 |
| Esra Yağışan | 34212 |
| İkranur Toksöz | 33928 |

---

Developed for the Sabancı University community.
