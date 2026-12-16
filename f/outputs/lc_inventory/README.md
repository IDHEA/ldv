# LC Inventory

A Flutter home inventory app for tracking possessions, photos, receipts, purchase details, and warranty dates. Inventory data and copied images are saved on the device. Export creates a CSV report and opens the system share sheet.

## Run

1. Install Flutter 3.38.1 or later and configure an Android or iOS device/emulator.
2. From this folder, run `flutter pub get`.
3. Run `flutter run`.

This source bundle contains the Flutter app code. Generate native platform scaffolding with `flutter create . --project-name lc_inventory` if it is not already present.

## Features

- Add and delete inventory entries, with category, room, value, purchase date, and warranty end date.
- Attach an item photo and receipt photo from the camera or photo library.
- Search items and filter by category.
- See estimated total value and warranty dates coming up in the next 30 days.
- Export the inventory as a shareable CSV file.

Photo access is requested by the operating system when you choose to add a photo. On iOS, add the `NSPhotoLibraryUsageDescription` and `NSCameraUsageDescription` keys to `ios/Runner/Info.plist` before using those features.
