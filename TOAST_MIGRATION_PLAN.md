# Snackbar to Toast Migration Plan (`opg_pro`)

Replace all `Get.snackbar(...)` calls with a centralized `AppToast` helper built on `fluttertoast` (already installed in `pubspec.yaml` and used in `login_view.dart` / `login_bloc.dart`).

---

## 1. Create a Centralized Toast Helper
- **File:** `lib/core/utils/app_toast.dart`
- **Methods:**
  - `AppToast.success(String message)` — green background (`#059669`), white text, `Toast.LENGTH_SHORT`, `ToastGravity.BOTTOM`.
  - `AppToast.error(String message)` — red background (`#DC2626`), white text, `Toast.LENGTH_LONG`, `ToastGravity.BOTTOM`.
  - `AppToast.info(String message)` — dark/slate background (`#1E293B`), white text, `Toast.LENGTH_SHORT`, `ToastGravity.BOTTOM`.
- Call `Fluttertoast.cancel()` before showing a new toast so rapid actions (e.g., bulk approvals or retries) don't queue up stale toasts.

---

## 2. Replace `Get.snackbar` Usages (15 total across 4 files)

| File | Count | Replacements |
|---|---|---|
| `lib/features/Aprovel/providers.dart` | 12 | Initial load error, validation warnings, Tally offline/unreachable, Tally update success, approval/rejection errors |
| `lib/features/Aprovel/VoucherDetailsPage.dart` | 1 | Approved / Rejected success notification after sheet closes |
| `lib/features/Aprovel/inbox_screen.dart` | 1 | Bulk approval/rejection summary notification |
| `lib/features/Aprovel/po_approval_screen.dart` | 1 | "Please select at least one voucher" info notification |

---

## 3. Optional Cleanup
- Standardize existing direct `Fluttertoast.showToast(...)` calls in `lib/features/auth/Login_UI/login_view.dart` and `lib/features/auth/logic/login_bloc.dart` to use `AppToast` for consistent styling and queue cancellation.

---

## 4. Verification
- Run `Select-String` across `lib/` to confirm `0` remaining `Get.snackbar` or `showSnackBar` calls.
- Run `flutter analyze --no-pub` on all modified files (0 errors).
- Test on Android (`flutter run --no-pub`) to verify toast positioning above the Liquid Glass dock and non-blocking behavior.
