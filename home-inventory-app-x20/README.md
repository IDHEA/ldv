# LC Inventory

A lightweight inventory app for LC Inventory, built for IT and ICT equipment and supplies.

## Start

Open `index.html` in a modern web browser. No installation or server is required.

## Features

- Dashboard counts for stock, item types, low stock, and locations
- Add, edit, search, filter, and delete inventory records
- CSV export for spreadsheet use
- Share inventory as a CSV attachment on browsers that support the device share sheet
- Local browser storage, so records remain on the same device and browser
- Responsive layout for desktop and mobile screens
- First-run account setup, sign-in, and sign-out on the current browser

The app opens with an empty inventory. On first use, create a local account, then sign in on later visits. Passwords are stored as PBKDF2 hashes in this browser. This local sign-in is a prototype convenience, not company-grade access control: accounts and inventory do not sync between devices or employees. A secure server is needed for shared company accounts.

Use **Share** to send a CSV copy of the current list using your device’s share options, or download a CSV to attach manually. This shares a snapshot of the inventory; it does not sync changes between employees. Inventory is stored only in the current browser.
