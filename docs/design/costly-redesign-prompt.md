# Costly — Full App Redesign — Design Prompt

Create a complete, production-ready **redesign of every screen in Costly**, a cross-platform personal finance app built with **Flutter** (Android, iOS, Web, Desktop) and backed by Firebase.

Costly tracks income and expenses, budgets, recurring transactions, savings goals, and debts. It also has analytics, transaction tags, bulk operations, dark mode, and user profiles.

This is a **full visual redesign**, not a rework of the features.

Keep every feature, data field, and user flow listed in this document.

Change only the visual design, the layout, and the interaction quality.

The final app should feel like:

**calm personal money coach + premium fintech app + fast everyday tracking tool**

and NOT like:

* a banking app for businesses
* an accounting spreadsheet
* a crypto trading dashboard
* a generic Material Design template
* a colorful gamified toy app
* a crowded admin panel

---

# 1. PRODUCT CONTEXT

## Users

People who want to track their personal spending without effort.

They open the app several times a day, usually to add one transaction in under 10 seconds.

A few times a month they review analytics, budgets, goals, and debts.

## Core jobs

1. Add an expense or income very quickly.
2. See "how much money do I have left this month" at a glance.
3. Understand where the money goes.
4. Stay inside a budget.
5. Make progress toward savings goals and pay off debts.

The user should feel:

**"I am in control of my money, and this app makes it easy."**

---

# 2. DESIGN PERSONALITY

The interface should communicate:

* calm
* clear
* trustworthy
* modern
* fast
* encouraging
* private and secure
* premium but friendly

Avoid:

* anxiety-inducing red everywhere
* shaming language about overspending
* visual noise
* dense tables
* decorative elements that slow the user down

Overspending should be communicated **clearly but gently**.

---

# 3. VISUAL STYLE

## Style

Soft modern fintech.

Use:

* clean, generous white space
* large, confident numbers for money
* rounded cards (soft shadows in light mode, tonal surfaces in dark mode)
* one strong brand gradient, used only on hero elements
* subtle depth, never heavy
* simple flat icons inside tinted rounded squares
* smooth, short micro-animations

Avoid:

* glassmorphism on content that must be read
* neumorphism (poor contrast)
* heavy gradients on every card
* thick borders
* more than one hero gradient per screen
* stock illustrations with people

The design must stay readable and fast on small Android phones.

---

# 4. COLOR PALETTE

Keep the existing brand identity: **deep purple + warm orange**. Refine it.

## Brand

| Token | Light | Dark |
|---|---|---|
| `primary` | `#5D3891` | `#9B7BD1` |
| `primaryContainer` | `#EDE6F7` | `#2E2340` |
| `onPrimary` | `#FFFFFF` | `#140E1F` |
| `accent` (orange) | `#F99417` | `#FFA940` |
| `accentContainer` | `#FFF1DE` | `#3A2A14` |

Brand gradient (hero cards only):
`#5D3891` → `#7B52AB` → `#9B6BD6` (135°)

## Semantic

| Token | Light | Dark | Use |
|---|---|---|---|
| `income` | `#16A34A` | `#4ADE80` | income amounts, positive trends |
| `expense` | `#E5484D` | `#FF6B6F` | expense amounts |
| `warning` | `#F59E0B` | `#FBBF24` | budget at 80%+ |
| `danger` | `#DC2626` | `#F87171` | budget exceeded, destructive actions |
| `info` | `#3B82F6` | `#60A5FA` | hints, notifications |
| `success` | `#16A34A` | `#4ADE80` | goal completed, debt paid |

## Neutrals

| Token | Light | Dark |
|---|---|---|
| `background` | `#F7F6FB` | `#0F0D14` |
| `surface` | `#FFFFFF` | `#1A1722` |
| `surfaceVariant` | `#F1EEF6` | `#24202E` |
| `border` | `#E7E3EF` | `#2E2A38` |
| `textPrimary` | `#1E1B26` | `#F4F2F8` |
| `textSecondary` | `#6B6577` | `#A39DB0` |
| `textDisabled` | `#B3ADBF` | `#5E5869` |

## Category / chart palette

Use these 10 colors in this fixed order for categories, chart segments, and goal colors. Each color must pass contrast on both backgrounds.

`#7B52AB`, `#F99417`, `#3B82F6`, `#14B8A6`, `#EC4899`, `#84CC16`, `#F43F5E`, `#8B5CF6`, `#0EA5E9`, `#EAB308`

## Color rules

* Income is always green. Expense is always red or coral. Never swap them.
* Never use color alone to show meaning. Also use `+`/`−` signs, icons, or labels.
* Use red only for real problems (expense amounts, exceeded budgets, delete actions).

---

# 5. TYPOGRAPHY

Font: **Plus Jakarta Sans** (Google Fonts). Fallback: system sans-serif.

All money amounts use **tabular figures** so that numbers align in lists.

| Style | Size / Weight | Use |
|---|---|---|
| `displayMoney` | 40 / 700 | hero balance |
| `headlineMoney` | 28 / 700 | card totals, amount input |
| `titleLarge` | 22 / 700 | screen titles |
| `titleMedium` | 17 / 600 | card titles, sheet titles |
| `bodyLarge` | 16 / 500 | list tile titles |
| `bodyMedium` | 14 / 400 | body text, subtitles |
| `labelMedium` | 13 / 600 | chips, buttons |
| `labelSmall` | 11 / 700, uppercase, +0.8 letter spacing | section headers |

Money format rules:

* Show the user's currency symbol (for example `$`, `Rs`, `€`).
* Show the currency symbol and decimals slightly smaller and lighter than the whole number in hero amounts.
* Use compact format on charts (`12.4K`).

---

# 6. SPACING, SHAPE, ELEVATION

* 4pt base grid. Common steps: 4, 8, 12, 16, 20, 24, 32, 40.
* Screen side padding: 20 (phone), 32 (tablet), centered max content width 1200 (desktop/web).
* Radius: `sm` 10 (chips, inputs), `md` 16 (tiles), `lg` 24 (cards), `xl` 28 (bottom sheets top corners), `full` (pills, avatars).
* Elevation (light mode): one soft shadow level for cards (`0 4 16 rgba(30,27,38,0.06)`), one for floating elements (`0 8 24 rgba(30,27,38,0.12)`).
* Elevation (dark mode): no shadows. Use `surface` / `surfaceVariant` tonal steps.
* Minimum touch target: 48 × 48dp.

---

# 7. ICONOGRAPHY

* One icon set only: rounded outline style (for example Phosphor Regular or Material Symbols Rounded).
* Filled variant only for the active navigation tab.
* Category icons sit inside a 40×40 rounded square (radius 12) tinted with the category color at 14% opacity. The icon itself uses the full category color.
* Icon sizes: 20 (inline), 24 (default), 28 (navigation).

---

# 8. MOTION

Short, purposeful, never decorative for its own sake.

| Motion | Duration | Curve |
|---|---|---|
| Tap feedback (scale 0.97) | 100ms | easeOut |
| Chip / toggle change | 180ms | easeOutCubic |
| Card and list item enter (fade + 12dp slide up, staggered 30ms) | 280ms | easeOutCubic |
| Screen transition (slide up) | 320ms | easeOutCubic |
| Auth screen transition (fade) | 250ms | easeOut |
| Bottom sheet open | 300ms | easeOutCubic |
| Balance number count-up | 600ms | easeOutExpo |
| Progress bar fill | 700ms | easeOutCubic |
| Chart draw-in | 600ms | easeOutCubic |

Celebrations (goal completed, debt fully paid) use one short confetti or check-mark burst, less than 1.2 seconds.

## Reduced motion

When the OS reduced-motion setting is on:

* Remove slides, count-ups, staggers, and confetti.
* Keep simple cross-fades of 150ms or less.
* Show final values immediately.

No information may depend on animation alone.

---

# 9. SHARED COMPONENT LIBRARY

Build these **once** as reusable Flutter widgets. Every screen must use them. Do NOT create one-off copies per screen.

## 9.1 Layout

### `AppScaffold`
Background color, safe area, responsive side padding, optional bottom navigation.

### `AppTopBar`
Variants:
* `large` — big title that collapses on scroll (Home, History, Analytics, Profile)
* `standard` — back button + centered or left title + optional actions
* `selection` — close button, "N selected", Select All, Delete

### `SectionHeader`
Uppercase small label (for example "ACCOUNT") + optional trailing action text ("See all").

### `AppBottomSheet`
Drag handle, title, optional subtitle, scrollable content, sticky bottom action button. Top radius 28.

## 9.2 Navigation

### `FloatingNavBar`
Floating pill bar with 4 tabs: **Home, History, Analytics, Profile**.
A raised center **"+" button** sits between History and Analytics and opens `QuickAddSheet`.
Active tab: filled icon + label + `primaryContainer` pill. Inactive: outline icon only.
Hides on scroll down and shows on scroll up.

On tablet: bottom bar stays. On desktop/web (≥1024px): converts to a left `NavigationRail` with labels.

### `QuickAddSheet`
Two large tiles: **Add Expense** (expense color) and **Add Income** (income color). Optional row of the 4 most-used categories for one-tap start.

## 9.3 Money and data display

### `MoneyText`
Formats an amount with the user's currency, sign, color by type, and tabular figures. Sizes: `display`, `headline`, `title`, `body`.

### `BalanceHeroCard`
Brand gradient card. Contains: label "Balance this month", `MoneyText.display`, and two sub-stats (Income ↑ green chip, Expenses ↓ red chip). Optional month switcher arrows.

### `StatCard`
Icon, label, amount, optional small trend text ("+12% vs last month").

### `TransactionTile`
* Leading: `CategoryIcon`
* Title (1 line, ellipsis)
* Subtitle: category · date or time
* Tag chips row (`#tag`, max 2 visible + "+N")
* Trailing: `MoneyText` with `+` (income) or `−` (expense)
* States: default, pressed, selected (checkbox on the left + `primaryContainer` background)
* Gestures: tap = edit, long-press = enter selection mode, tap tag = filter by tag
* Optional swipe-to-delete on mobile with undo snackbar

### `DateGroupHeader`
"Today", "Yesterday", or "Mon, 14 Sep" + daily net total on the right.

### `CategoryIcon`
Tinted rounded square with category icon. Sizes: 32, 40, 56.

### `ProgressBarWithLabel`
Label, "spent / limit", percentage, and a rounded bar.
Color rules: `primary` below 80%, `warning` from 80% to 99%, `danger` at 100%+ (bar stays full, shows "Over by $X").

### `CircularProgressRing`
For savings goals and the budget summary. Center text shows percentage.

### `AppDonutChart`
Donut with center label ("TOTAL" + amount). Tap a segment to highlight it and show its value in the center. Paired with `ChartLegendList` (color dot, name, amount, percentage).

### `AppBarChart`
6-month bars with month labels, compact amount axis, and a tooltip on tap. Variants: single series, grouped (income vs expenses).

### `MiniTrendChart`
Small bar chart for a category trend card.

Use `fl_chart` for all charts.

## 9.4 Inputs

### `AmountInput`
Very large centered amount (`headlineMoney`+), currency symbol prefix, auto-focus, numeric keypad, hint "0.00". Color tint follows transaction type.

### `AppTextField`
Label above, hint, optional prefix icon, optional suffix (show/hide password), helper text, error text. States: default, focused (primary border), error, disabled, read-only.

### `CategorySelector`
Horizontal scrollable chips (icon + name). The selected chip uses category color. The last chip is **"+ New"** and opens `CategoryEditorSheet`.

### `CategoryEditorSheet`
Name field (hint "Category name"), icon grid, color swatches (chart palette), live preview chip, Save button.

### `TagInputField`
Text field. Enter or comma adds a `#tag` chip. Each chip has a remove "×". Shows recent tags as suggestions.

### `DateField` / `TimeField`
Read-only field that opens the platform date or time picker. Quick chips for dates: Today, Yesterday.

### `SegmentedToggle`
2–3 segment pill control with animated sliding indicator.

### `AppSwitchTile`
Settings row with a switch.

### `DropdownField`
For options such as recurring duration and currency.

### `SearchField`
Pill search input with clear button.

### `FilterChipRow`
Horizontal chips with active state and a count badge.

## 9.5 Actions and feedback

### `AppButton`
Variants: `primary` (filled), `secondary` (tonal), `outline`, `text`, `destructive`, `google` (Google logo + "Continue with Google"). Sizes: `large` (56), `medium` (48). States: default, pressed, loading (spinner, keeps width), disabled.

### `AppFab`
Round "+" button used on list screens (Recurring, Savings Goals, Debts).

### `ConfirmDialog`
Title, message, Cancel + confirm. Destructive variant uses a red confirm button and an optional password field.

### `AppToast`
Top toast (the app already uses a top toast). Variants: success, error, info. Optional "Undo" action.

### `EmptyState`
Simple line illustration or large icon in a tinted circle, title, subtitle, optional primary button.

### `SkeletonLoader`
Shimmer placeholders that match the real layout: tile, card, chart.

### `ErrorState`
Icon, "Something went wrong", message, Retry button.

### `ActiveFilterBanner`
Pill banner at the top of a list: "Filtered by #groceries" + clear "×".

### `SettingsTile`
Leading icon in tinted square, title, subtitle, trailing chevron, switch, or value text. Destructive variant in red.

### `ProfileAvatar`
Circular photo or initials fallback. Optional camera badge. Shows an upload progress overlay ("Uploading photo…").

### `PhotoSourceSheet`
Two options: **Choose from Gallery**, **Take a Photo**. Optional **Remove photo**.

---

# 10. SCREENS

For every screen, design: **default, loading, empty, and error states**, in **light and dark mode**.

---

## 01 — Splash Screen

Route: `/splash_screen`

Purpose: Brand moment while the app checks the login state.

Components:
* Full-screen brand gradient (light and dark versions)
* App logo mark, animated scale + fade in
* Wordmark "Costly"
* Tagline, for example "Know where your money goes."
* Small loading indicator at the bottom

Behavior: Redirects to Login (signed out) or Home (signed in). Maximum visible time: about 1.5 seconds.

---

## 02 — Login Screen

Purpose: Sign in fast. Returning users are the main case.

Layout (top to bottom):
* Logo mark + short brand illustration or abstract gradient shape
* Title "Welcome back"
* Subtitle "Sign in to continue tracking"
* `AppTextField` Email (hint `name@example.com`, email keyboard, mail icon)
* `AppTextField` Password (hint "Enter your password", lock icon, show/hide toggle)
* Row: **Remember me** checkbox
* `AppButton.primary` "Sign In" (loading state)
* Divider with "or"
* `AppButton.google` "Continue with Google"
* Footer: "Don't have an account? **Sign up**"

States: field validation errors, wrong credentials error toast, loading.

---

## 03 — Register Screen

Layout:
* Back button
* Title "Create your account"
* Subtitle "Start tracking in less than a minute"
* `AppTextField` Full name (hint `John Doe`, person icon)
* `AppTextField` Email (hint `name@company.com`)
* `AppTextField` Password (hint `••••••••`, show/hide toggle)
* Password strength hint bar
* `AppButton.primary` "Create Account"
* Divider "or"
* `AppButton.google` "Continue with Google"
* Footer: "Already have an account? **Sign in**"

---

## 04 — Home Dashboard

Route: `/home_dashboard`

Purpose: Answer "how am I doing this month?" in 2 seconds, then let the user add a transaction.

Layout:
* **Header row**: greeting ("Good morning,"), user first name, `ProfileAvatar` (tap opens Profile), notification bell icon (opens Notification Settings)
* **`BalanceHeroCard`**: balance this month, Income sub-stat, Expenses sub-stat
* **Quick actions row** (4 round icon buttons with labels): Add Expense, Add Income, Budgets, Goals
* **Monthly Budget card** (only when a budget exists): "Monthly Budget", `ProgressBarWithLabel` with spent / limit and "% used", "X left for N days" helper text. When no budget exists, show a small prompt card "Set a monthly budget" → Budget Settings.
* **Income / Expenses entry cards** (two side-by-side `StatCard`s): tap opens Income List or Expense List
* **Category shortcut chips**: top spending categories this month with amounts
* **Recent Transactions** section: `SectionHeader` "Recent Transactions" + "See all" → History, then 5–8 `TransactionTile`s
* `FloatingNavBar`

States:
* Skeleton loaders for the hero card and list
* Empty state for a new user: "No transactions yet" + "Add your first expense" button
* Pull-to-refresh

Background behavior: due recurring transactions are created when this screen opens. Show an info toast: "2 recurring transactions added".

---

## 05 — Add Expense Screen

Purpose: Add an expense in under 10 seconds.

Layout:
* `AppTopBar.standard`: close/back, title "Add Expense"
* `AmountInput` (auto-focused, expense tint)
* `AppTextField` Title (hint "e.g. Grocery Shopping")
* `CategorySelector` (expense categories) + "+ New" → `CategoryEditorSheet`
* `DateField` with quick chips Today / Yesterday
* `TagInputField`
* `AppTextField` Notes, multiline (hint "Add additional details…"), collapsed by default behind "+ Add note"
* Sticky bottom `AppButton.primary` "Save Expense" (disabled until amount, title, and category are valid)

After save: success toast, return to the previous screen. If this expense exceeds the budget, show a warning toast ("You've gone over your Food budget").

---

## 06 — Add Income Screen

Same structure as Add Expense, with the **income** tint.

* Title "Add Income"
* `AmountInput`, Title (hint "e.g. Salary"), income `CategorySelector` + "+ New", `DateField`, `TagInputField`, Notes
* Sticky "Save Income" button

---

## 07 — Edit Transaction Screen

Layout:
* `AppTopBar.standard`: back, title "Edit Transaction", delete icon action
* `SegmentedToggle`: **Expense | Income** (switching changes tint and category list)
* `AmountInput`
* Title, `CategorySelector` + "+ New", `DateField`, `TagInputField`, Notes
* Sticky "Save Changes" button
* Delete → `ConfirmDialog.destructive` ("Delete this transaction?")

---

## 08 — Transactions History

Route: `/transactions_history`

Purpose: Find, filter, and clean up transactions.

Layout:
* `AppTopBar.large` "History"
* `SearchField` (search by title, category, notes)
* `FilterChipRow`: All / Income / Expenses, Category ▾, Date range ▾
* `ActiveFilterBanner` when a tag filter is active ("Filtered by #tag" + clear)
* Summary strip: "In +$X · Out −$Y" for the current filtered results
* List grouped by `DateGroupHeader`, with `TransactionTile`s
* `FloatingNavBar`

Interactions:
* Tap tile → Edit Transaction
* Tap `#tag` chip → apply tag filter
* Long-press → selection mode: `AppTopBar.selection` ("N selected", Select All, Delete). Tiles show checkboxes. The navigation bar hides.
* Back button in selection mode exits selection mode (does not leave the screen)
* Delete → `ConfirmDialog.destructive` ("Delete N transactions?") → toast with Undo

States: skeleton, empty ("No transactions yet"), no results ("No matches for 'coffee'" + Clear filters).

---

## 09 — Income List Screen

Layout:
* `AppTopBar.standard` "Income"
* `StatCard` total income (this month) + small 6-month mini chart
* Date-grouped list of income `TransactionTile`s
* Bulk selection mode (same as History): count, Select All, Delete
* `ConfirmDialog` "Delete income"
* `EmptyState` "No income recorded" + "Add Income" button

---

## 10 — Expense List Screen

Same as Income List, with expense styling.

* Title "Expenses", total expenses card, grouped list, bulk selection, `ConfirmDialog` "Delete expense", `EmptyState` "No expenses recorded" + "Add Expense" button.

---

## 11 — Analytics

Route: `/analytics`

Layout:
* `AppTopBar.large` "Analytics"
* Date range pill under the title ("This month ▾"). Tap opens a range picker with presets: This month, Last month, Last 3 months, This year, Custom. When a custom range is active, show a clear "×".
* Tab bar (`SegmentedToggle` style): **Expenses | Income | Trends**
* `FloatingNavBar`

### Expenses tab
* `StatCard` total expenses for the range + trend vs previous period
* `AppBarChart` last 6 months of expenses (current month highlighted)
* `AppDonutChart` by category, center "TOTAL" + amount
* `ChartLegendList`
* "Top Categories" list. Each row: `CategoryIcon`, name, "N Transactions", amount, and a `ProgressBarWithLabel` "% of limit" when a category budget exists
* Empty state "No expense data"

### Income tab
* `StatCard` total income for the range
* `AppBarChart` last 6 months of income
* Grouped `AppBarChart` **Income vs Expenses** (6 months) + net savings figure
* "Income by Source" `AppDonutChart` + legend
* Empty state "No income data"

### Trends tab
* Title "Category Spending Trends", subtitle "6-month history per category"
* Responsive grid of cards (1 column on phone, 2 on tablet, 3 on desktop). Each card: `CategoryIcon`, name, this month amount, `MiniTrendChart`, change vs last month (↑/↓ with percentage)
* Empty state "No spending data yet"

---

## 12 — Profile

Route: `/profile`

Layout:
* **Profile header card**: `ProfileAvatar` with camera badge (→ `PhotoSourceSheet`, upload overlay), name, email, `AppButton.secondary` "Edit Profile"
* `SectionHeader` **MONEY TOOLS**
  * `SettingsTile` Budget Settings — "Set monthly spending limits"
  * `SettingsTile` Recurring Transactions — "Manage repeating income & expenses"
  * `SettingsTile` Savings Goals — "Track progress toward financial goals"
  * `SettingsTile` Debts & Loans — "Track money you owe or are owed"
* `SectionHeader` **PREFERENCES**
  * `SettingsTile` Notifications — "Daily reminders & budget alerts"
  * `SettingsTile` Appearance — current value ("System") → `AppearanceSheet`
  * `SettingsTile` Currency — "Rs (LKR)" → `CurrencyPickerSheet`
* `SectionHeader` **ABOUT**
  * `SettingsTile` Check for updates — "Installed vX.Y.Z · GitHub releases" (states: checking, up to date, update available with Download button)
* `SectionHeader` **ACCOUNT**
  * `SettingsTile` Change Password — "Update your account password" → `ChangePasswordSheet`
  * `SettingsTile.destructive` Delete Account — "Permanently remove your account and data" → `DeleteAccountDialog`
* `AppButton.outline` "Log Out" (with confirm dialog)
* App version text
* `FloatingNavBar`

### Sheets and dialogs on this screen

**`AppearanceSheet`** — three large selectable cards with mini previews: Light, Dark, System default.

**`CurrencyPickerSheet`** — `SearchField` + list rows (symbol badge, currency name, code, check on selected).

**`ChangePasswordSheet`** — Current password, New password, Confirm new password (all with show/hide), "Update Password" button. Hidden for Google-only accounts, with an info note.

**`DeleteAccountDialog`** — warning icon, clear explanation that all data is deleted permanently, password field (hint "Enter your password to confirm"), Cancel + red "Delete".

---

## 13 — Edit Profile

Layout:
* `AppTopBar.standard` "Edit Profile"
* Large `ProfileAvatar` (120dp) + "Change photo" text button → `PhotoSourceSheet`, "Uploading photo…" overlay
* `AppTextField` Full name (hint "Enter your full name")
* `AppTextField` Email (read-only, lock icon, helper "Email can't be changed")
* `AppTextField` Phone (hint `+1 234 567 890`, phone keyboard)
* `DropdownField` Currency
* Sticky "Save Changes" button (enabled only when something changed)

---

## 14 — Budget Settings

Route: `/budget_settings`

Layout:
* `AppTopBar.standard` "Budget Settings"
* Month switcher pill ("September 2026" with ‹ ›)
* **Overall budget card**: label "Monthly limit", large `AmountInput`-style field, `ProgressBarWithLabel` of current spending against it
* `SectionHeader` **CATEGORY LIMITS** + helper "Leave empty for no limit"
* One row per expense category: `CategoryIcon`, name, compact amount field (hint "No limit"), thin progress bar of this month's spend
* Warning note when the sum of category limits is larger than the overall limit
* Sticky "Save Budget" button

---

## 15 — Recurring Transactions

Route: `/recurring_transactions`

Layout:
* `AppTopBar.standard` "Recurring"
* Summary row: "Monthly impact: +$X income · −$Y expenses"
* `SegmentedToggle`: All | Income | Expenses
* List of **`RecurringCard`**:
  * `CategoryIcon`, title, `MoneyText`
  * Frequency badge (Daily / Weekly / Monthly)
  * "Next: 1 Oct 2026", end info ("Ends Mar 2027" or "No end")
  * Active switch (inactive cards look muted)
  * Overflow menu: Edit, Delete
* `AppFab` "+"
* `EmptyState` "No recurring transactions" / "Tap + to add one"

### `RecurringEditorSheet`
* `SegmentedToggle` Expense | Income
* `AmountInput`
* Title
* `CategorySelector`
* `SegmentedToggle` frequency: Daily | Weekly | Monthly
* `DateField` Start / next due date
* `DropdownField` Duration: 3 months, 6 months, 12 months, Custom months, No end
* Number field "Number of months" (only when Custom months is selected)
* Notes
* Sticky "Save" button

---

## 16 — Savings Goals

Route: `/savings_goals`

Layout:
* `AppTopBar.standard` "Savings Goals"
* **Summary hero card**: total saved / total target across all goals, `CircularProgressRing`, number of goals completed
* Grid of **`GoalCard`** (1 column on phone, 2 on tablet+):
  * Goal icon in its goal color
  * Goal name
  * `MoneyText` saved "of" target
  * `ProgressBarWithLabel` + "% saved"
  * Deadline ("By 20 Dec 2026 · 94 days left", warning color if close or overdue)
  * `AppButton.secondary` small "+ Add"
  * Completed state: "Done!" badge with success color and check icon, add button hidden
  * Overflow menu: Edit, Delete
* `AppFab` "+"
* `EmptyState` "No savings goals yet" / "Tap + to create a goal"

### `GoalEditorSheet` ("New Savings Goal")
* Live preview of the `GoalCard` at the top
* Name field
* Target amount field
* Deadline `DateField` (optional)
* "Icon" label + icon grid
* "Color" label + color swatches
* Sticky "Create Goal" button

### `AddContributionSheet` ("Add to <goal name>")
* Current progress summary
* Amount field + quick chips (+10, +50, +100 in the user's currency)
* "Save" button
* When the goal is reached: short success celebration

---

## 17 — Debts & Loans

Route: `/debts`

Layout:
* `AppTopBar.standard` "Debts & Loans"
* Two summary `StatCard`s side by side: **I owe** (expense color) and **Owed to me** (income color)
* `SegmentedToggle`: **Owed by me | Owed to me**
* List of **`DebtCard`**:
  * Debt name
  * "To: person" or "From: person" with an initials avatar
  * `MoneyText` paid "of" total
  * `ProgressBarWithLabel` of repayment
  * Due date chip (red "Overdue" chip when late)
  * Notes preview (1 line)
  * `AppButton.secondary` "Record Payment"
  * Fully paid state: "Paid off" success badge
  * Overflow menu: Edit, Delete
* `AppFab` "+"
* `EmptyState` "No debts recorded" / "Tap + to add a debt or loan"

### `DebtEditorSheet` ("Add Debt / Loan")
* `SegmentedToggle` Owed by me | Owed to me
* Name / description
* Person
* Total amount
* Amount already paid
* Due date (optional)
* Notes
* Sticky "Save" button

### `RecordPaymentSheet` ("Record payment for <debt name>")
* Remaining amount summary
* "Amount paid" field + "Pay full remaining" chip
* "Save" button

---

## 18 — Notification Settings

Route: `/notification_settings`

Layout:
* `AppTopBar.standard` "Notifications"
* Permission banner (only if notifications are blocked): info message + "Open settings" button
* **Daily reminder card**:
  * `AppSwitchTile` "Enable daily reminder" + subtitle "A gentle nudge to log today's spending"
  * `SettingsTile` "Reminder time" with value ("8:00 PM") → time picker. Disabled look when the switch is off.
* **Alerts card**:
  * `AppSwitchTile` "Budget exceeded alerts" + subtitle "Get notified when you go over a limit"
* Notification preview mock (how the reminder looks on the lock screen)
* `AppButton.outline` "Send test notification" with bell icon

---

# 11. STATE COVERAGE CHECKLIST

Every list or data screen must have all of these designed:

* Loading (skeleton that matches the layout)
* Empty (first-time user)
* No results (filters or search active)
* Error (with Retry)
* Offline (small banner: "You're offline. Changes will sync later.")
* Success feedback (toast)
* Destructive confirmation (dialog)

Every form must have:

* Default, focused, filled, error, disabled
* Button loading state
* Unsaved-changes warning when leaving a changed form

---

# 12. RESPONSIVE LAYOUT

| Width | Layout |
|---|---|
| < 600 (phone) | single column, `FloatingNavBar`, bottom sheets |
| 600–1023 (tablet) | 2-column grids for cards, wider side padding, bottom sheets become centered dialogs max 560 wide |
| ≥ 1024 (desktop / web) | left `NavigationRail`, max content width 1200, Home uses 2 columns (hero + budget on the left, recent transactions on the right), Analytics charts side by side, add/edit screens open as centered dialogs |

Support keyboard navigation and visible focus rings on web and desktop.

---

# 13. ACCESSIBILITY

* Text contrast WCAG AA minimum (4.5:1 body, 3:1 large text and icons).
* All touch targets at least 48 × 48dp.
* Support system font scaling up to 200% without clipping money amounts (amounts may wrap or shrink to fit).
* Every icon-only button has a semantic label.
* Charts have a text alternative (legend list with values is always visible).
* Income and expense are always shown with sign and label, not only color.
* Reduced motion respected (see section 8).

---

# 14. DARK MODE

Dark mode is a first-class design, not an inverted light mode.

* Use the dark tokens from section 4.
* No pure black (`#000000`) backgrounds.
* No shadows. Separate surfaces with tonal steps.
* The brand gradient stays but is slightly deeper.
* Charts use the same category palette. Check that each color has enough contrast on `#1A1722`.
* Theme options: Light, Dark, System default (stored with the existing `ThemeProvider`).

---

# 15. FLUTTER IMPLEMENTATION STRUCTURE

Design the system so it maps directly to Flutter code.

```text
lib/
├── theme/
│   ├── app_colors.dart        // light + dark color tokens
│   ├── app_typography.dart    // text styles, tabular figures
│   ├── app_spacing.dart       // spacing, radius, elevation
│   └── app_theme.dart         // ThemeData light + dark
├── widgets/
│   ├── layout/                // AppScaffold, AppTopBar, SectionHeader, AppBottomSheet
│   ├── navigation/            // FloatingNavBar, QuickAddSheet
│   ├── money/                 // MoneyText, BalanceHeroCard, StatCard, TransactionTile, DateGroupHeader
│   ├── charts/                // AppDonutChart, AppBarChart, MiniTrendChart, ChartLegendList
│   ├── progress/              // ProgressBarWithLabel, CircularProgressRing
│   ├── inputs/                // AmountInput, AppTextField, CategorySelector, TagInputField, DateField, SegmentedToggle
│   ├── feedback/              // AppButton, AppFab, ConfirmDialog, AppToast, EmptyState, SkeletonLoader, ErrorState
│   └── profile/               // ProfileAvatar, PhotoSourceSheet, SettingsTile
└── screens/                   // existing screens, rebuilt with the widgets above
```

Colors must be read from the theme (for example `Theme.of(context).extension<AppColors>()`). Do NOT hard-code hex values inside screens.

## Example widget APIs

```dart
MoneyText(
  amount: 1250.50,
  type: TransactionType.expense, // income | expense | neutral
  size: MoneySize.headline,      // display | headline | title | body
  showSign: true,
);

TransactionTile(
  transaction: tx,
  selected: false,
  selectionMode: false,
  onTap: () {},
  onLongPress: () {},
  onTagTap: (tag) {},
);

ProgressBarWithLabel(
  label: 'Monthly Budget',
  spent: 820,
  limit: 1000, // color switches at 80% and 100%
);

AppButton(
  label: 'Save Expense',
  variant: AppButtonVariant.primary, // primary | secondary | outline | text | destructive | google
  size: AppButtonSize.large,
  loading: false,
  onPressed: () {},
);

EmptyState(
  icon: PhosphorIcons.wallet,
  title: 'No transactions yet',
  subtitle: 'Add your first expense to get started',
  actionLabel: 'Add Expense',
  onAction: () {},
);
```

Do NOT create separate, slightly different copies of these widgets per screen.

---

# 16. DELIVERABLES

Create, in this order:

1. **Design tokens sheet** — colors (light + dark), typography, spacing, radius, elevation, icons.
2. **Component library page** — every component from section 9 with all variants and states.
3. **All 18 screens** — light and dark, phone size (390 × 844).
4. **All sheets and dialogs** listed in section 10.
5. **State screens** — loading, empty, no results, error for each list screen.
6. **Tablet and desktop versions** of Home, History, Analytics, and Profile.
7. **Interaction notes** for bulk selection, quick add, filters, and celebrations.

---

# 17. CONSISTENCY — CRITICAL

Every screen must clearly belong to the **same app**.

Do not allow differences between screens such as:

* different card radius or shadow
* different button heights or styles
* different income/expense colors
* different ways to show money amounts
* different list tile layouts for transactions
* different empty-state styles
* different top bar styles for the same screen type
* different icon styles

Lock the design tokens and component library **first**.

Then build every screen **only** from those tokens and components.

---

# 18. MOST IMPORTANT DESIGN RULE

Costly is used many times a day for a few seconds each time.

Every design choice must make the two most common tasks faster:

1. **Add a transaction** — reachable in one tap from any main screen, savable in under 10 seconds.
2. **See the month's status** — balance, spending, and budget readable in under 2 seconds on Home.

Money numbers are the hero of the interface. Decoration is never more important than the numbers.

The user should naturally feel:

**"Open, tap, done. I always know where my money stands."**

---

# FINAL CREATIVE DIRECTION

Take the existing Costly app (deep purple + warm orange brand, Flutter, Firebase) and turn it into a polished, modern, premium personal finance experience.

Keep every feature, field, and flow. Rebuild the look with one strict design system: clear money typography, soft rounded cards, one confident brand gradient, calm semantic colors, and fast, gentle motion.

The result should feel:

**clean, calm, trustworthy, fast, premium, and encouraging.**

It should look strong enough to sit next to the best personal finance apps on the App Store and Google Play.

---

# 19. IMPLEMENTATION PHASING

Delivered as independent phases, each with its own implementation plan and PR. The app must build and run after every phase — no feature flags, no compatibility shims; each screen is replaced in place when its phase lands.

* **Icon set**: `phosphor_flutter` package (Phosphor Regular, per §7), new dependency.
* **Fonts**: `google_fonts` package for Plus Jakarta Sans (§5).
* **Phase A — Foundation**: `lib/theme/` (`app_colors.dart`, `app_typography.dart`, `app_spacing.dart`, `app_theme.dart`, colors exposed via `ThemeExtension`), add `google_fonts` + `phosphor_flutter` to `pubspec.yaml`, full `lib/widgets/` component library from §9 (layout, navigation, money, charts, progress, inputs, feedback, profile). No screens touched.
* **Phase B — Auth + Home**: `/splash_screen`, login, register, `/home_dashboard`, `FloatingNavBar`, `QuickAddSheet`.
* **Phase C — Transactions**: add_expense, add_income, edit_transaction, `/transactions_history`, income_list, expense_list.
* **Phase D — Analytics**: `/analytics` (Expenses / Income / Trends tabs).
* **Phase E — Profile + financial tools**: `/profile`, edit_profile, `/budget_settings`, `/recurring_transactions`, `/savings_goals`, `/debts`, `/notification_settings`.

`Costly App.html` (bundled visual mockup, not statically parseable) is a reference to open in a browser when a screen's exact layout is ambiguous; this document is the authoritative spec.
