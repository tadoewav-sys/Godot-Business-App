# Tallydesk

An offline desktop register, inventory tracker and financial dashboard for a small shop. Built in GDScript for **Godot 4.7 Standard** with the Compatibility renderer. Fonts and icons are bundled. No account, server, add-on or payment provider is needed.

## Open the app

1. Extract the entire project ZIP to a writable folder. Install [Godot 4.7 Standard](https://godotengine.org/download/archive/4.7-stable/) or a 4.7 patch release.
2. In Godot’s Project Manager choose **Import**, select this folder’s `project.godot`, and open it. Let Godot finish importing the assets.
3. Press **F5** or click **Run Project**. The main scene is `scenes/main.tscn`. For a separate desktop window, turn off game embedding in the editor. The minimum window is 1060 × 620.
4. Start with **Settings** and enter the business name, currency code, tax percentage, units and expense categories. Edit the default Owner under **Employees**. The initial shop has no transactions or products.
5. To explore first, choose **Open sample shop** on the dashboard or in Settings. It generates a separate shop only when requested. **Exit sample shop** returns to your own ledger. A restart always opens your own shop.

You can also run the project from a terminal in the extracted folder. Replace `godot` with the path to the Godot executable if needed.

```sh
godot --headless --editor --quit-after 180
godot --path .
```

The first command gives the editor time to import assets and exit. During Linux testing, the shorter `--headless --import` command intermittently aborted on editor shutdown after import. Opening the project normally or using the command above worked.

For a standalone build, install the matching Godot export templates under **Editor → Manage Export Templates**. In **Project → Export**, add the desired desktop platform, choose **Export all resources in the project** and export outside the source folder. Keep any companion PCK beside the executable. Distribute the license notices listed below with exported copies.

## Everyday tasks

- **Inventory** → **Add product**. Give each product a unique SKU or barcode. Choose each, g, kg, oz, lb, L or a custom unit. Enter the price and cost for one of that unit. Enable fractions for quantities such as 0.375 kg. After a stock movement, keep the original unit and precision so historical amounts remain meaningful.
- Use the **package with a plus** beside a product to receive a purchase or enter a signed adjustment. A purchase replaces the current cost of all units. An adjustment records a cost for reference. Enter stock purchases here to avoid counting them twice as operating expenses. Use **Stock history** to trace changes. Archiving removes a product from checkout and keeps its balance and history. Reactivate it with the **Archived** filter.
- **Point of sale**. Search by name or category, or focus the search box and scan an exact SKU followed by Enter. Use **+**, edit the quantity, choose the employee and enter any percentage discount. Use **Review sale** and then **Complete sale** once payment has been received. Stock and the sale commit together. A cart follows you between screens and is discarded on app exit.
- **Save receipt** writes a standalone HTML receipt. Find it under **Settings → Receipts** and print from a browser. To reprint an original, open its row in **Sales & returns**.
- **Sales & returns**. Use the arrow on a sale, choose **Return items**, then enter the quantities. Defaults return the entire outstanding balance. Use zero for skipped items. Confirm the refund and issue payment separately. Each return retains its own date, reverses the original costs and restores stock, including for archived products.
- **Budget & expenses**. Set a monthly limit per category. Warnings start at 80%. Record each expense against its actual date. **Repeat** copies an earlier entry into a form with today’s date for review. Posting recurring charges is manual.
- **Employees**. Add names and roles, then use **Configure sharing** to choose two people, a profit basis, a pool percentage and the first person’s split. **Split evenly** sets 50/50. Shares are estimates, separate from revenue, cash and expenses.
- **Reports**. Enter inclusive dates as YYYY-MM-DD, optionally choose filters and click **Apply filters**. The applied selection is displayed above the results. **Export CSV** writes a summary, sales and return lines, expenses or inventory balances. Inventory, expenses and sales history also export their current selections. Use **Settings → Exports** to find the files. Import as UTF-8, comma-separated, and set SKU to text to preserve leading zeros.

## Calculations and assumptions

| Figure | Rule |
| --- | --- |
| Checkout | Round price × quantity per line. Subtract the percentage discount and add sales tax on the reduced subtotal. Round discount and tax once per order. |
| Sales revenue | Sales after discounts less returned revenue. Tax is excluded. |
| Cost of goods sold (COGS) | Units sold × cost saved at checkout, less original costs of returned units. |
| Gross profit | Revenue − COGS |
| Estimated net profit | Gross profit − recorded operating expenses |
| Inventory value | Sum of each product’s closing balance × its most recently entered applicable cost. Includes archived and negative stock. |
| Remaining budget | Monthly category limit − expenses dated in that category and month |
| Estimated shares | Positive gross or net profit × pool percentage, divided by the configured split. The second employee receives the remaining cents. |

The **Formula guide** is available in the sidebar. Sales are credited to the selected employee. Returns reduce that employee’s sales on the return date. Discounts and tax are allocated by differences in rounded cumulative totals. Partial returns divide remaining amounts proportionally, with the final return clearing all remaining cents.

Reports use the local calendar. Product filters use the sale-time category for sales and the current catalog for inventory. Expenses have no product allocation, so product-filtered reports omit net profit. Employee filtering includes only assigned expenses. Inventory balances always cover the shop. Shares appear for an unfiltered team over the selected range, using the current rules.

## Local data and recovery

**Settings → Open data folder** opens Godot’s `user://` directory. The actual ledger path is also shown in Settings. It usually resolves to one of these locations.

| Platform | Directory |
| --- | --- |
| Windows | `%APPDATA%\Godot\app_userdata\Tallydesk\` |
| macOS | `~/Library/Application Support/Godot/app_userdata/Tallydesk/` |
| Linux | `~/.local/share/godot/app_userdata/Tallydesk/` |

- `ledger.json` contains version 1 of the real shop. `sample.json` is independent. JSON stores money as integer cents, units as thousandths and percentages as hundredths of a percent.
- Each change is checked in memory, written to a sibling `.new` file, flushed, read back and rotated into place. The last committed generation is retained as `.previous`. At startup, an invalid or missing ledger triggers a check of the previous and temporary files, in that order. If no existing copy is valid, writes are blocked until a valid backup is restored.
- Use **Settings → Make backup**, then copy the resulting JSON from **Backups** to another drive. Keep backups private. **Restore backup** validates the selected file, asks before replacement and saves a safety copy of a readable current ledger. Restore replaces the current shop and clears the cart. It does not merge records.
- Run one instance per data directory. The app detects a changed file before saving. It provides no synchronization, record locking, authentication or encryption. Employee roles are descriptive. Use operating-system permissions and backups to protect the files.

Tallydesk uses one currency at a time, two decimal places for prices and money, up to three for quantities, and a period as the decimal separator. Changing the currency code relabels balances without conversion. Saved receipts retain the original code. There is one tax-exclusive rate and one order discount. This is a management estimate using replacement cost for stock, with no FIFO, automatic tax filing, payroll processing, payment capture or cash reconciliation. The whole JSON ledger is rewritten on each commit, so it is best suited to modest local datasets.

## Verification

Run both suites after import, from the project folder. They use disposable files separate from your shop.

```sh
godot --headless --script res://tests/ledger_test.gd
godot --headless --script res://tests/ui_test.gd
```

The 68 ledger checks and 83 UI checks were exercised on Linux using Godot 4.7 and 4.7.2. The ledger suite covers numeric limits, date and filter handling, stock reconciliation, duplicate checkout, return rounding, budget and sharing rules, stale writes, damaged files and recovery. The UI suite loads the real scene, emits form and button signals, opens a new app instance, reads CSV exports and checks rollback through a saved backup. Add `-- --keep` to the UI command to inspect its test files.

For a quick manual check, start with a clean test shop. Set tax to 7.5%, add a second employee alongside the Owner and enable a 100% net profit pool with a 50/50 split. Create 4 kg of a product priced at 12.00 with a unit cost of 4.00. Sell 1.25 kg with a 10% discount. Expect 2.75 kg left, revenue of 13.50, tax of 1.01 and a receipt total of 14.51. Restart and confirm one sale. Set a budget of 10.00 and record a 1.00 expense. Expect 9.00 remaining, 7.50 net profit and 3.75 per employee. Return the entire sale. Stock should be 4 kg again, net profit −1.00, both shares zero and both transaction records available.

## Project map

| Path | Purpose |
| --- | --- |
| `project.godot`, `scenes/` | Project entry point, main scene, reusable cards and dialogs |
| `core/values.gd`, `core/ledger.gd` | Schema defaults, decimal helpers and business operations |
| `core/storage.gd`, `core/files.gd` | JSON validation, save rotation, backups, CSV and receipts |
| `core/metrics.gd`, `core/sample.gd` | Report calculations and the optional shop generator |
| `features/` | Dashboard, POS, inventory, sales, expenses, employees, reports and settings |
| `ui/` | Navigation, reusable screen helpers, themed controls and charts |
| `tests/` | Ledger and scene integration tests |
| `assets/` | Inter typeface under the [SIL Open Font License](assets/fonts/OFL.txt) and [Lucide icon notices](assets/icons/LICENSE.txt) |

Godot is distributed under the [MIT license](https://godotengine.org/license/). Include the applicable [Godot and third-party notices](https://docs.godotengine.org/en/4.7/about/complying_with_licenses.html) when distributing an engine binary.
