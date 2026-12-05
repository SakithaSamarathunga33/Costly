# Costly · Aurora design system — Codex brief

You are the visual designer for **Costly**, a local-only personal-finance app
for Android (Flutter), built for Sri Lanka (currency **Rs / LKR**). Home and
Activity are already shipped in the new **Aurora** direction. Your job is to
extend that direction to every other screen and component, and to draw a new
premium icon set, so the whole app reads as one product.

Use your built-in image generation tool. Do not write HTML, do not use
Superdesign, Figma or any tool that needs a sign-in, and do not edit code.

## 1. Look at these first (the source of truth)

| File | What it shows |
|---|---|
| `docs/design/activity-redesign/ref-home-dark.png`, `ref-home-light.png` | Shipped Home, both themes |
| `docs/design/activity-redesign/activity-aurora.png` | Activity concept (shipped) |
| `assets/source/aurora_dark.png`, `aurora_light.png` | The aurora artwork itself |
| `assets/icons/*.png` | The CURRENT category icons, to be replaced (do not copy their style) |

## 2. The Aurora rules (every board)

- **Hero:** the top of a main screen sits directly on the aurora artwork
  (violet / indigo ribbons on near-black; a pearl lilac wash in light), run
  up under the status bar. Title in Geist ~30pt bold, a one-line subtitle at
  75% ink, frosted circle buttons (44pt) on the right.
- **Sheet:** content below rises as a sheet with 28pt rounded top corners
  and a hairline top edge, over the foot of the glow.
- **Pushed screens** (Budget, Goals, Debts, Wallets, Categories, Settings):
  a shorter aurora hero (back button, title, one key figure), then the sheet.
- **Frosted glass** for anything on the aurora: chips, pills, circle buttons
  (white at ~10% border on dark; white 60–72% fill on light).
- **Cards on the sheet:** dark `#15151C` with 1px `#24242E` border and no
  shadow; light white with a soft lavender-tinted shadow. Radius 20.
- **Lists:** group related rows in ONE card with hairline dividers, never a
  heavy card per row. Section titles are sentence case, Geist 17pt semibold,
  primary ink. Never uppercase tracked labels.
- **Colour:** brand purple `#7046B8` is the only accent; lavender ink
  `#C4B5FD` dark / `#7046B8` light; ~90% neutral. Dark background `#0B0B10`,
  light `#F7F6FA` (cool, never beige or cream).
- **Money:** green and red ONLY mean money. Income green (`#34D399` dark /
  `#13775C` light) with "+", expenses soft red (`#FF8A8F` / `#B93A43`) with
  "−", transfers neutral with no sign. Budget bars: purple under 80%, gold
  from 80%, red at 100% plus an icon and a word.
- **Type:** Geist for headings and every money figure (tabular numbers);
  Inter for body. Material Symbols Rounded for app chrome.
- **Navbar** (main screens only): a floating frosted glass pill, 4 tabs Home,
  Activity, Analytics, Profile; only the ACTIVE tab shows its label, on a
  soft purple-tinted pill with a filled lavender icon.
- **Never:** emoji, gradient text, "New ✨" badges, glossy blobs, lorem ipsum.
- **Brand logos** (shops, banks): draw them as neutral rounded tiles with the
  brand's NAME and main colour only. Do not invent or redraw real logos; the
  app uses the brands' official files.

Each board: landscape ~2400×1600, the board name top-left, then the listed
screens as modern Android phones (390×844pt, status bar 9:41). For each
screen show **dark and light side by side**. Finished, shipped quality
(Revolut / Apple Wallet level), crisp legible text, realistic Sri Lankan data
(Keells, Dialog, PickMe, Rs amounts).

## 3. Boards to produce

Save each to `docs/design/aurora-system/` with the file name given.

1. **`01-add-expense.png` — the add sheet, with the new Shops strip.**
   - Step 1: the amount pad (Expense / Income toggle, boxed amount, date and
     details pills, note field, keypad, Next).
   - Step 2: category grid with the NEW icons, and above it a new
     **"Shops"** strip: a horizontal row of round brand tiles (Keells,
     Cargills Food City, Arpico, PickMe, Uber Eats, Dialog, Netflix,
     Spotify, Daraz, More). Tapping one picks the shop as the title and its
     category, shown as a selected ring.
   - The **"All shops" sheet** from More: search field, groups Groceries,
     Food delivery, Transport, Bills & phone, Subscriptions, Fashion,
     Electronics; a 4-column grid of brand tiles with names.
2. **`02-analytics.png` — Analytics.** The Expenses tab (total, trend,
   Amount / Percentage toggle, donut, category cards with bars) and the
   Trends tab (one card per category with 6 bars). Aurora hero with a
   frosted date-range pill; tabs Expenses / Income / Trends on the sheet.
3. **`03-profile.png` — Profile and settings.** Profile (avatar card with
   Transactions / Budgets / Goals counts, grouped rows: Money tools,
   Preferences, Your data, About) and Notification settings.
4. **`04-budget-goals.png` — Budget and Savings goals.** Budget (overall
   ring, Spent / Left, one row per category with a threshold bar) and
   Savings goals (featured goal with a big ring, other goals as rows).
5. **`05-debts-wallets.png` — Debts and Wallets.** Debts (summary I owe /
   Owed to me, three-way toggle with Pay later, cards with due status) and
   Wallets (total, one row per wallet with bank logo, "4 of 10 wallets").
6. **`06-recurring-categories-sms.png`.** Recurring transactions (monthly
   impact, Active / Paused rows), Categories (Expense / Income toggle, one
   card of rows with the NEW icons) and the Bank SMS inbox (switches, "3 to
   review · Ignore all", alert rows with bank logo and Add).
7. **`07-components.png` — components sheet.** On one board, dark above
   light: primary / secondary / text buttons, the FAB, segmented control,
   frosted chips and pills, text field (idle, focused, error), toast with
   Undo, bottom sheet with grabber, confirm dialog, empty state, skeleton
   rows, progress ring and bar (purple / gold / red), list row variants.
8. **`08-setup.png` — first run.** The three setup steps (your money stays
   on this phone, keep a backup, name / currency / App lock) on the aurora.

## 4. The new category icon set

Save `docs/design/aurora-system/icons-sheet.png`: ONE square image, a 7×7
grid on a flat `#FFFFFF` background with generous even spacing, each cell
holding one icon centred, **no labels, no grid lines**, every icon the same
visual size and style. Style: modern premium 3D-soft "clay" icons, gentle
rounded forms, soft studio lighting, subtle inner gradient, no outlines, no
text, no faces, one or two hues per icon plus white, colours vivid but
calm. They will be shown on a soft tinted tile, so give each icon its own
transparent-looking silhouette (keep the background pure white so it can be
removed).

Draw these 43, in this order, left to right, top to bottom (row by row; the
last 6 cells stay empty):

restaurant (plate, fork and knife), directions_car (car), shopping_bag,
shopping_cart, receipt_long (bill), movie (clapperboard), local_hospital
(medical cross / pill), school (graduation cap), flight (plane), payments
(banknotes), work (briefcase), trending_up (rising chart), card_giftcard
(gift), bolt (lightning / electricity), home (house), more_horiz (three dots
in a rounded square), pets (paw), fitness_center (dumbbell), coffee (cup),
wifi, phone_android (phone), laptop, brush (paint brush), music_note,
sports_esports (game controller), child_care (baby bottle), checkroom
(t-shirt on hanger), local_grocery_store (basket of groceries),
local_gas_station (fuel pump), local_parking (P sign), build (wrench),
savings (piggy bank), attach_money (coin stack), account_balance (bank
building), store (shop front), favorite (heart), sports_soccer (ball), cake,
local_laundry_service (washing machine), book, handyman (toolbox),
psychology (brain / wellbeing), smart_toy (robot).

## 5. When done

Reply with every file path and, per board, two sentences on the decisions
and anything you could not render exactly.
