# XeraFarm

English | [Bahasa Indonesia](README.md)

A Flutter-based layer poultry farm management app for Android and iOS. XeraFarm helps record coop population, daily egg production, flock health, warehouse stock, sales, receivables and payables, employees, and reports in one app.

## Screenshots

Real screenshots rendered from the app UI with sample farm data.

| Home and Main Menu | Operations Menu |
| --- | --- |
| <img src="docs/screenshots/beranda-menu-utama.svg" alt="XeraFarm home with population, production, HDP, sales summary, and main menu" width="260"> | <img src="docs/screenshots/menu-operasional.svg" alt="XeraFarm operations menu: coops, daily production, health, sales, schedule, egg prices, and receivables" width="260"> |

| Warehouse Menu | Reports Menu |
| --- | --- |
| <img src="docs/screenshots/menu-gudang.svg" alt="XeraFarm warehouse stock and low-stock alerts" width="260"> | <img src="docs/screenshots/menu-laporan.svg" alt="XeraFarm complete report with production chart and stock value" width="260"> |

## Key Features

- **Home**: flock population, latest production, HDP, FCR, and today's sales at a glance.
- **Coops**: coop data and flock population.
- **Daily production**: egg, feed, HDP, and FCR recording.
- **Health**: vaccines, medicine, vitamins, and examinations.
- **Schedule**: vaccine and medication reminders.
- **Warehouse**: feed and operational stock with low-stock alerts.
- **Sales (POS)**: egg and product transactions, including barcode scanning.
- **Egg prices**: daily egg price recording.
- **Receivables and payables**: business debt tracking.
- **Employees**: employee data, attendance, and tasks.
- **Journal and reports**: farm financial and operational summaries, exportable to Excel, CSV, and PDF.
- **Account**: farm profile, members, devices, and app settings.

## Technology

- Flutter and Dart
- Android and iOS
- GitHub Actions for unsigned iOS builds
- Supabase prepared as backend, not yet live for general users

## Running the Project

```bash
flutter pub get
flutter run
```

Android build:

```bash
flutter build apk --release
```

iOS builds require macOS and Xcode. The GitHub Actions workflow in this repo builds an unsigned IPA for sideload testing, not for the App Store or TestFlight.

## License

Business/commercial license with mandatory reporting and copyright attribution. See [LICENSE](LICENSE). Any use, copying, modification, distribution, or commercial deployment must be reported to and approved in writing by the copyright holder, with copyright attribution retained.
