# Twetter — Flutter Inventory Management App
## Project Reference Document

> **Purpose:** Authoritative reference for AI-assisted development. Covers structure, architecture, design patterns, known flaws, and recommended improvements.  
> **Last analysed:** 2026-04-14  
> **Flutter SDK requirement:** `>=3.2.2 <4.0.0`  
> **App version:** `1.0.0+1`

---

## 1. Project Overview

**App name in code:** `twetter` (package name)  
**Described as:** `"Factory"` (pubspec description — likely placeholder)  
**Real purpose:** A local-first inventory management tool for a garment/textile factory. Manages:

- **Pieces** — fabric pieces with per-size stock counts
- **Customers** — names & contact numbers
- **Orders** — links customers to pieces with payment tracking (total, paid, due)

The app is entirely **offline**, using [Hive](https://pub.dev/packages/hive) as a local NoSQL database. There is no backend, no authentication, and no network layer.

---

## 2. Directory Structure

```
twetter/
├── lib/
│   ├── main.dart                    # Entry point; Hive init + adapter registration
│   ├── theme.dart                   # AppTheme class (light, dark, earth themes)
│   ├── data.dart                    # Empty file (placeholder/dead code)
│   │
│   ├── models/
│   │   ├── customer.dart            # Hive model — Customer (typeId: 0)
│   │   ├── customer.g.dart          # Hive generated adapter
│   │   ├── order.dart               # Hive model — Order (typeId: 1)
│   │   ├── order.g.dart             # Hive generated adapter
│   │   ├── piece.dart               # Hive model — Piece (typeId: 2)
│   │   └── piece.g.dart             # Hive generated adapter
│   │
│   ├── services/
│   │   ├── customers_service.dart   # CRUD via Hive box (index-based for C/U/D)
│   │   ├── orders_services.dart     # CRUD via Hive box (index-based for C/U/D)
│   │   └── pieces_services.dart     # CRUD via Hive box (key-based using piece.id)
│   │
│   ├── providers/                   # All files are 100% commented out (dead code)
│   │   ├── customer_data_provider.dart
│   │   ├── order_provider.dart
│   │   └── piece_provider.dart
│   │
│   ├── screens/
│   │   ├── dashboard.dart           # Home screen with 4-tile grid + quick stats
│   │   ├── stock_screen.dart        # Expandable piece list + custom expansion tile
│   │   ├── customer_screen.dart     # Customer list with pending payment totals
│   │   ├── customer_details_screen.dart # Per-customer order history (SliverAppBar)
│   │   └── order_screen.dart        # Full order list with search + expansion
│   │
│   ├── widgets/
│   │   ├── dashboard_tile.dart      # Stateless card tile for dashboard grid
│   │   ├── add_piece_dialog.dart    # Dialog: create new piece with sizes
│   │   ├── edit_quantity_dialog.dart # Dialog: edit/delete piece sizes & quantities
│   │   ├── order_dialog.dart        # Dialog: place a new order (customer + piece + payment)
│   │   ├── order_details_dialog.dart # 100% commented out (dead code)
│   │   └── size_quantity_entry_widget.dart # Reusable size+quantity input row with max enforcer
│   │
│   └── utility/
│       └── piece_search_delegate.dart # SearchDelegate for stock screen search
│
├── pubspec.yaml
├── analysis_options.yaml
└── test/
    └── widget_test.dart             # Default Flutter test stub (no real tests)
```

---

## 3. Data Models

### 3.1 `Customer` (Hive typeId: 0)

| Field | Type | Notes |
|---|---|---|
| `id` | `String` | UUID v4, mutable (non-final) ⚠️ |
| `name` | `String` | Required |
| `contactNo` | `String?` | Optional |

- Has `toString()` override.
- `fromJson`/`toJson` are **commented out** — remnant of old SharedPreferences approach.
- `id` is declared as non-`final` (`String id`) which is a bug risk.

### 3.2 `Order` (Hive typeId: 1)

| Field | Type | Notes |
|---|---|---|
| `piece` | `String` | Stores `pieceNumber` string (not piece ID) ⚠️ |
| `sizesQuantityMap` | `Map<String, int>` | Size label → quantity |
| `date` | `DateTime` | Order creation time |
| `customerName` | `String` | Denormalised string, not customer ID ⚠️ |
| `customerId` | `String?` | Present but nullable and redundant with name |
| `totalPayment` | `double` | |
| `paymentDone` | `double` | |
| `paymentDue` | `double` | Stored redundantly (`total - done`) ⚠️ |

- Has `fromJson` factory (no `toJson`) — partial JSON support.
- Orders are **never updated or deleted** anywhere in the UI.
- Stock is deducted at order-placement time but order→piece link uses `pieceNumber` string, not an ID.

### 3.3 `Piece` (Hive typeId: 2)

| Field | Type | Notes |
|---|---|---|
| `id` | `String` | UUID v4, auto-generated if null |
| `pieceNumber` | `String` | Human-readable identifier |
| `sizesQuantityMap` | `Map<String, int>` | Size label → stock quantity |

- Has `copyWithSizesQuantityMap()` method — used correctly in editing.
- Has `fromJson` factory.
- Uses `box.put(piece.id, piece)` so stored by key (good for updates/deletes).

---

## 4. State Management

**Pattern used:** None / manual `setState` + `FutureBuilder`

There is **no state management library** (no Provider, Riverpod, BLoC, etc.). Each screen:

1. Instantiates service classes directly (e.g., `final _pieceService = PiecesService()`)
2. Calls async service methods in `initState` or button handlers
3. Calls `setState(() {})` after mutation to trigger rebuilds

The `providers/` directory exists but contains only commented-out code from an earlier SharedPreferences approach that was abandoned when Hive was adopted. These files are dead code.

---

## 5. Data Layer (Services)

Each service wraps Hive box operations. Key design observation:

| Service | Box key strategy | Get-by-ID |
|---|---|---|
| `CustomerService` | Position index (`box.getAt(index)`) | ❌ Index-based |
| `OrdersService` | Position index (`box.getAt(index)`) | ❌ Index-based |
| `PiecesService` | String key = `piece.id` | ✅ Key-based |

**Anti-pattern:** `CustomerService` and `OrdersService` open the Hive box on **every single method call** via `await Hive.openBox(...)`. Opening an already-open box is safe in Hive but is inefficient and semantically odd. The box should be opened once and held.

**Debug prints in production:** `PiecesService.deletePieceById()` contains three `print()` statements that should be removed.

---

## 6. Theming

Defined in `lib/theme.dart` via the `AppTheme` class.

**Three themes defined:**
- `AppTheme.lightTheme` — Teal/blue tones (`#176B87`), light background (`#EEF5FF`)
- `AppTheme.darkTheme` — Material dark colors (`#BB86FC`, `#03DAC6`)
- `AppTheme.earthTheme` — Warm sandy/earthy tones — **defined but never used** ⚠️

**Usage in `main.dart`:**
```dart
theme: AppTheme.lightTheme,
darkTheme: AppTheme.darkTheme,
themeMode: ThemeMode.system,  // auto switches based on OS setting
```

**Font:** Google Fonts `Roboto` via `GoogleFonts.robotoTextTheme()`.

**Deprecated API usage:** Several theme properties use deprecated Flutter 2.x APIs:
- `ElevatedButton.styleFrom(primary: ...)` → should be `backgroundColor:`
- `TextButton.styleFrom(primary: ...)` → should be `foregroundColor:`
- `Theme.of(context).errorColor` → should be `Theme.of(context).colorScheme.error`
- `colorScheme.background` → deprecated, use `colorScheme.surface`
- Several `textTheme` style names deprecated: `headline5`, `headline6`, `subtitle1`, `subtitle2`, `bodyText1`, `bodyText2`, `caption` → should use Material 3 names (`titleLarge`, `titleMedium`, `bodyLarge`, etc.)

---

## 7. Dependencies

### Runtime

| Package | Version | Purpose |
|---|---|---|
| `uuid` | `^3.0.4` | Generate piece/customer UUIDs |
| `shared_preferences` | `^2.0.7` | Listed but **not actively used** ⚠️ |
| `hive` | `^2.2.3` | Local NoSQL database |
| `hive_flutter` | `^1.1.0` | Flutter integration for Hive |
| `google_fonts` | `^4.0.0` | Roboto font |
| `intl` | `^0.17.0` | Date formatting in order views |
| `flutter_staggered_animations` | `^1.1.1` | Stagger animations in lists |
| `cupertino_icons` | `^1.0.2` | iOS-style icons |
| `collection` | *(transitive)* | `firstWhereOrNull` in `order_dialog.dart` |

### Dev

| Package | Version | Purpose |
|---|---|---|
| `hive_generator` | `^1.1.3` | Code-gen for Hive adapters |
| `build_runner` | `^2.1.11` | Drives code generation |
| `flutter_lints` | `^2.0.0` | Lint rules |

**`shared_preferences` is a dead dependency** — it's imported in the now-fully-commented-out provider files. Safe to remove.

---

## 8. Navigation

Uses simple `Navigator.push` / `MaterialPageRoute`. No named routes, no router package.

```
DashboardScreen (home)
  ├── → StockScreen
  ├── → CustomerScreen
  │     └── → CustomerDetailsScreen
  └── → OrderScreen
```

The **Reports** tile on the dashboard has a commented-out `Navigator.pushNamed` — the Reports screen has never been built.

---

## 9. Identified Flaws & Code Smells

### 🔴 Critical / Functional Bugs

1. **Orders reference pieces by name string, not ID** (`Order.piece` = `pieceNumber`). If a piece is renamed (which isn't possible now, but…) or deleted, historical orders become orphaned with a dangling string reference.

2. **Customer matching by name string** in `OrdersService.getOrdersByCustomerName()` and throughout the app. If two customers share a name, data is commingled. Payment totals will be wrong.

3. **`paymentDue` is stored redundantly** in Order. It's always `totalPayment - paymentDone`, but storing it separately means the three values can become inconsistent if editing is ever introduced.

4. **No order editing or deletion.** Once an order is placed, there is no way to update payment status or correct errors. This is a significant UX gap for the stated business purpose.

5. **Stock deduction is one-way only.** When an order is placed, stock is deducted from the piece. But if order is cancelled/corrected there is no mechanism to restore stock.

6. **`Customer.id` is non-final.** The `id` field is declared as `String id` (not `final`), making it mutable. This could cause accidental mutations.

### 🟡 Architecture / Design Issues

7. **All providers are 100% dead code.** The `providers/` directory contains three files that are entirely commented out. They should be deleted or properly implemented.

8. **`order_details_dialog.dart` is 100% dead code.** The entire file is commented out and the class is never used. Should be deleted.

9. **`data.dart` is an empty file.** Only contains two blank lines — dead file, should be deleted.

10. **No state management library.** Data is loaded via `FutureBuilder` and manual `setState` calls. This causes multiple redundant async fetches (e.g., `OrderDialog` fetches both customers and pieces independently from `CustomerScreen` which already has them). State is not shared.

11. **Service classes open the Hive box on every call.** Each method does `await Hive.openBox(...)`. Should open once in the constructor or cache the box reference.

12. **Hive TypeIds registered but not defensive.** If typeIds change order or new models are added without care, Hive can corrupt stored data. No documentation/guard against this.

13. **`PieceSearchDelegate` creates a new `PiecesService()` instance.** A new service class is instantiated inside the `SearchDelegate`. No caching; every keystroke triggers a full `getAllPieces()` call.

14. **`StockScreen` sorts on every `build()` call.** `List.from(_pieces)` + `.sort()` inside `build()` is wasteful; sorting should be done once after data loads.

15. **Double `setState` calls in `StockScreen`.** When adding a piece: `setState(() { _loadPieces(); })` and then `.then((_) { setState(() {}); })` — two rebuilds are triggered.

16. **`StatefulBuilder` used unnecessarily** in `CustomerDetailsScreen.build()`. The outer `Scaffold` wraps its `body` in a `StatefulBuilder` that provides a local `setState` which is never actually called — this builder achieves nothing.

17. **`_listKey` (`SliverAnimatedListState`) is declared but only used in `_onOrderPlaced`.** The `_buildOrdersList` method builds a `SliverAnimatedList` with `key: _listKey` but the initial list is never inserted through the key. Only new orders are inserted; this is inconsistent.

18. **`CustomerScreen` fetches all orders to compute pending payments.** A linear-time scan `_calculateTotalPaymentPending` is run for every customer in the list, iterating all orders each time. O(customers × orders) complexity that will degrade with scale.

19. **`earthTheme` is defined but never applied.** Three full themes are configured in `theme.dart` but only two are wired in to `MaterialApp`; earthTheme is unreachable dead code.

20. **Import style inconsistency.** Some imports use relative paths (`import './models/customer.dart'`) while others use package paths (`import 'package:twetter/screens/stock_screen.dart'`). Should be standardised.

### 🟢 Minor / Style Issues

21. **`@override` missing on `MyApp()` constructor.** `MyApp()` has no `const` keyword and no `super.key` pattern.

22. **`avoid_print` lint not enforced.** `pieces_services.dart` has three `print()` calls. The `analysis_options.yaml` leaves `avoid_print: false` commented, so the linter won't warn.

23. **`collection` package implicit transitive dependency.** `order_dialog.dart` uses `firstWhereOrNull` from the `collection` package, but it is not listed as an explicit dependency in `pubspec.yaml`.

24. **Inconsistent const usage.** Some widgets use `const` constructors; many don't where they could.

25. **`SizeQuantityEntryWidget` validator fires even when field is intentionally left 0.** Every size field for a piece will show an "Enter a quantity" error on submit unless the user fills it — which may be intentional, but is confusing UX since some sizes may not be part of an order.

---

## 10. What Works Well

- ✅ **Clean folder structure** — `models/services/screens/widgets/utility` separation is logical.
- ✅ **Hive integration is correct** — adapters registered correctly, type IDs unique.
- ✅ **`PiecesService` uses proper key-based storage** — making updates/deletes reliable.
- ✅ **`copyWithSizesQuantityMap()` on `Piece`** — good immutable-ish update pattern.
- ✅ **`SizeQuantityEntryWidget` has a `_MaxValueFormatter`** — prevents entering quantities beyond stock, well-thought-out.
- ✅ **Stagger animations on lists** — polished UX detail.
- ✅ **Duplicate piece name validation** in `AddPieceDialog`.
- ✅ **Delete-all with text confirmation** on StockScreen — safe destructive action pattern.
- ✅ **`Future.wait([...])` for parallel fetches** in `CustomerScreen` and `OrderDialog`.
- ✅ **Theme is centralised** in a single `AppTheme` class — not scattered throughout the app.

---

## 11. Recommended Improvements (Priority Order)

### P0 — Correctness

1. **Fix customer matching**: Store and match customers by `customerId` (UUID), not by name string.
2. **Fix order→piece reference**: Store `piece.id` in `Order.piece`, not `pieceNumber`.
3. **Remove redundant `paymentDue` storage**: Make it a computed getter (`totalPayment - paymentDone`).
4. **Add order editing/payment update flow**: At minimum, allow marking an order as fully paid.

### P1 — Architecture

5. **Delete dead code**: Remove `providers/` directory, `order_details_dialog.dart`, `data.dart`.
6. **Add a state management solution**: Recommend `Riverpod` or `Provider` — particularly to avoid re-fetching data on every screen load and share state between screens.
7. **Cache Hive boxes**: Open boxes once (in service constructors) and reuse.

### P2 — Performance & UX

8. **Sort pieces after load**, not on every `build()` in `StockScreen`.
9. **Implement the Reports screen**: Currently a dead dashboard tile.
10. **Add order deletion** or at least an "order cancellation" flow that restores stock.
11. **Add customer editing** (rename, update contact no.) and customer deletion.
12. **Fix deprecated API usage** — update `ElevatedButton.styleFrom(primary:)`, `Theme.of(context).errorColor`, all deprecated `textTheme` names.

### P3 — Hygiene

13. **Remove `shared_preferences` dependency** (unused).
14. **Add `collection` as an explicit dependency**.
15. **Standardise imports** to package-style (`package:twetter/...`).
16. **Add `avoid_print: true`** in `analysis_options.yaml` and remove debug prints.
17. **Mark `Customer.id` as `final`**.
18. **Write actual tests** — the test file is the default Flutter stub only.

---

## 12. Key Design Decisions to Preserve

| Decision | Rationale |
|---|---|
| **Hive for storage** | Offline-first, no backend — good fit |
| **Theme centralised in `AppTheme`** | Keeps theming coherent; extend for new themes |
| **Pieces use UUID key in Hive** | Enables reliable lookup/delete without index fragility |
| **Custom `_MaxValueFormatter`** | Prevents invalid quantity input without runtime errors |
| **`copyWithSizesQuantityMap` on Piece** | Prefer this pattern over direct mutation |

---

## 13. File-Level Quick Reference

| File | Status | Notes |
|---|---|---|
| `main.dart` | ✅ Active | Entry point; clean |
| `theme.dart` | ✅ Active | Has deprecated APIs; `earthTheme` unused |
| `data.dart` | 🗑️ Dead | Empty — delete |
| `models/customer.dart` | ⚠️ Active | `id` non-final; commented JSON methods |
| `models/order.dart` | ⚠️ Active | Missing `toJson`; redundant `paymentDue` field |
| `models/piece.dart` | ✅ Active | Best-structured model |
| `services/customers_service.dart` | ⚠️ Active | Index-based; opens box every call |
| `services/orders_services.dart` | ⚠️ Active | Index-based; opens box every call |
| `services/pieces_services.dart` | ⚠️ Active | Key-based (good); has debug prints |
| `providers/*.dart` | 🗑️ Dead | All content commented out — delete |
| `screens/dashboard.dart` | ✅ Active | Reports tile is dead |
| `screens/stock_screen.dart` | ⚠️ Active | Double setState; sort in build() |
| `screens/customer_screen.dart` | ⚠️ Active | O(n*m) payment calc |
| `screens/customer_details_screen.dart` | ⚠️ Active | Unnecessary StatefulBuilder |
| `screens/order_screen.dart` | ✅ Active | Clean with good animation |
| `widgets/dashboard_tile.dart` | ✅ Active | Clean stateless widget |
| `widgets/add_piece_dialog.dart` | ✅ Active | Solid; duplicate-name validation |
| `widgets/edit_quantity_dialog.dart` | ✅ Active | Good copyWith usage |
| `widgets/order_dialog.dart` | ⚠️ Active | Customer matched by name; stock not restored |
| `widgets/order_details_dialog.dart` | 🗑️ Dead | Entirely commented out — delete |
| `widgets/size_quantity_entry_widget.dart` | ✅ Active | Best widget in the project |
| `utility/piece_search_delegate.dart` | ⚠️ Active | New service instance per search; no tap action |
