# Costly · Moon design for every page — Codex brief

Costly is a personal finance app for Sri Lanka (currency **Rs**). Its Home was
rebuilt around a moon in a cloudy sky that wanes as the month's budget is
spent. Draw every other page in that same world, so the app feels like one
place seen at one moment of the night (dark) and early morning (light).

Use the built-in image generation tool only. No HTML, SVG, canvas or code.

## Look at these first

| File | Use it for |
|---|---|
| `docs/design/moon/pages/ref-home-dark.png`, `ref-home-light.png` | The real Home: sky, moon, spacing, type, buttons, navigation bar. Match these most closely. |
| `docs/design/Costly Finance Dashboard Under Moonlight.png`, `docs/design/Pastel Lavender Finance Dashboard.png` | The level of polish |
| `docs/design/aurora-system/01…08-*.png`, `docs/design/activity-redesign/activity-aurora.png` | What each page contains today. Take the content, NOT the look. |

## Output

One landscape image per page, 3:2, highest resolution available: **two phone
screens side by side, the dark theme on the left and the light theme on the
right**, same layout and text, each about 9:19.5 with softly rounded corners on
a plain mid-grey-violet #8C88A0 board. No device frames, hands, captions or
extra screens. Straight-on, flat, pixel-crisp, all text perfectly legible.

## Shared rules (every page)

**Sky.** The top of each page is open sky running up behind the status bar
and melting into the page with no edge, card or line. Main tabs (Activity,
Analytics, Profile) and all other pages use a SHORTER sky than Home: about 28%
of the height. Dark: violet-black #0B0B14 to midnight violet, a few tiny stars,
silky violet moonlit clouds low on the right. Light: lavender-blue #B4BEF0 to
lilac to #F7F6FA, bright soft clouds. The left stays calm for text.

**The moon has a meaning, so it is not decoration.** It appears only where
this brief says so. When it does: pearl and violet, soft, brightest at a glowing
rim, exactly as on Home.

**Page.** Below the sky, open layout on the plain page colour. Rows sit
straight on the page with hairline dividers; no card around lists. Use a solid
card only where the brief asks: dark #15151C with a 1px #24242E edge, light
#FFFFFF with a soft lavender shadow, radius 22.

**Type.** Geist-like geometric sans, equal-width digits. Page title 30px bold;
ONE large figure per page, about 44px, with "Rs" smaller and dimmer; section
titles 17px semibold; body 15px; captions 13px. Sentence case only.

**Colour.** About 90% neutral. Violet #7046B8 fills the main button only;
violet ink is #C4B5FD on dark and #7046B8 on light. Expenses #FF8A8F dark /
#B93A43 light with "−". Income #34D399 dark / #13775C light with "+". Gold
#F5C451 dark / #8A6100 light is a warning, always with an icon. Red and green
mean money and nothing else.

**Icons.** Category icons are glossy soft-3D objects on 44px rounded tiles.
Everything else is one family of thin rounded outline icons.

**Buttons.** Main button: a violet pill, 56px high. Secondary: round 56px
buttons in the page's card colour. Header buttons: 44px frosted circles.

**Navigation bar (main tabs only).** The floating capsule from the Home
reference, 28px above the bottom with wide side margins, never a full-width
bar: 66px high, frosted, four tabs. Only the active tab has a label, beside its
filled icon, inside a violet inner pill. The other three are icons only. List
content continues behind it. Other pages have NO navigation bar; they have a
frosted back button at the top left.

**Spacing.** 20px side margins, 8px grid, 28px between sections, one shared
right edge for amounts. Calm, few elements, generous space.

**Never:** real bank, shop or card brands, dollar signs, uppercase labels,
garbled text, neon, heavy gradients, glass cards in lists, a second moon.

---

## 1. `activity.png` · Activity (main tab)

Idea: a calm night log. Sky and clouds only, no moon.
- Title "Activity"; on the right frosted search, filter and select buttons.
- A frosted pill "December 2026" with a down chevron.
- Slim row like Home's: "In" "+Rs 185,000", thin divider, "Out" "−Rs 30,590".
- Segmented control: "All" (selected), "Income", "Expenses", "Transfers".
- "Today" with the day's total "−Rs 7,760" in grey on the right, then rows:
  grocery basket, "Supermarket", "Food · 9:20 AM", "−Rs 6,840"; tuk-tuk,
  "Tuk-tuk ride", "Transport · 8:05 AM", "−Rs 920".
- "Yesterday", "+Rs 182,501": banknotes, "Salary", "Income · 12:00 PM",
  "+Rs 185,000"; phone, "Phone bill", "Bills · 10:15 AM", "−Rs 2,499".
- "Friday, 25 December": coffee cup, "Café", "Food · 7:32 AM", "−Rs 1,250".
- A round violet "+" button floating above the navigation bar on the right.
- Navigation: Activity active (receipt icon).

## 2. `analytics.png` · Analytics (main tab)

Idea: spending as a constellation. In the sky, six small glowing stars, one
per month, joined by a fine line that rises and falls: the six-month chart. The
last star, December, is larger with a soft halo. This replaces a normal chart.
- Title "Analytics"; a frosted pill "December 2026".
- Large figure "−Rs 30,590", caption "This month", and "↘ 12% from last month".
- Under the stars: "Jul" "Aug" "Sep" "Oct" "Nov" "Dec".
- Segmented control: "Expenses" (selected), "Income", "Trends".
- Section "Where it went": Home's segmented bar, thicker (20px), in violet,
  orange, pink and grey.
- Rows with an icon, name, a thin bar in the category's colour, amount and
  chevron: "Food" "Rs 14,570"; "Shopping" "Rs 8,990"; "Entertainment"
  "Rs 2,850"; "Bills" "Rs 2,499".
- Navigation: Analytics active (pie icon).

## 3. `profile.png` · Profile (main tab)

Idea: quiet and personal. Sky and clouds only.
- A large round violet avatar "S" with a thin light ring, "Sakitha", and
  "Saved only on this phone"; a small frosted "Edit" pill on the right.
- Three small figures in one row with thin dividers: "128" "Transactions",
  "4" "Budgets", "2" "Goals".
- "Money tools", two-column grid of compact tiles, each with an outline icon
  and a name: "Budget", "Recurring", "Savings goals", "Debts & loans",
  "Wallets", "Categories".
- "Preferences", open rows: "Notifications", "Appearance" with "Dark" (the light
  screen says "Light"), "Currency" with "LKR", "App lock" with a switch on.
- "Your data" is just starting behind the navigation bar.
- Navigation: Profile active (person icon).

## 4. `budget.png` · Budget

Idea: the moon IS the budget. The only page besides Home with the same moon:
half lit, large, at the top right, partly cropped, clouds crossing its lower
edge. Sky about 40% of the height.
- Back button; title "Budget".
- "Left to spend", large "Rs 29,410", "of Rs 60,000 · 5 days to go"; the label
  "49% left" with a fine line to the moon's lit edge.
- A frosted pill "December 2026" with small arrows on both sides.
- A card "Monthly limit" with an editable field "Rs 60,000".
- "By category", each row with an icon, the name, a small moon-phase disc (24px)
  showing what is left, "Rs X left" and the limit: "Food" "Rs 5,430 left" "of
  Rs 20,000"; "Shopping", warning icon in gold, "Rs 1,010 left" "of Rs 10,000";
  "Transport" "Rs 4,080 left" "of Rs 5,000"; "Bills" "No limit".
- A violet pill button "Save budget" at the bottom.

## 5. `goals.png` · Savings goals

Idea: goals are moons that fill up. Here a moon waxes towards full as money is
saved.
- Back button, title "Savings goals", frosted "+" button.
- Large "Rs 245,000", caption "saved so far".
- Featured goal, centred and large (about 200px): a moon 68% lit with the
  glowing rim. Under it "New laptop", "68% there", "Rs 170,000 of Rs 250,000",
  "Due 30 Jun 2027", and a violet pill button "Add money".
- "Other goals", rows with a 40px small moon at its own phase: "Emergency fund"
  "Rs 60,000 of Rs 200,000" "30%"; "Trip to Ella" "Rs 15,000 of Rs 20,000"
  "75%".

## 6. `debts.png` · Debts & loans

Idea: a debt is an eclipse that passes: the more is paid, the more light
returns. A thin ring of light with a wide, soft glow sits at the top right, 40%
of it bright, the rest faint. Not frightening, just calm.
- Back button, title "Debts & loans", large "Rs 48,500", caption "still to pay".
- Segmented control: "I owe" (selected), "Owed to me", "Pay later".
- Rows, each with a 40px progress ring, name, a second line, amount and a small
  pill "Record payment": "Nimal" "Due 5 Jan · Rs 10,000 of Rs 25,000 paid"
  "Rs 15,000"; "Office loan" "Due 28 Dec · Due soon" in gold with a clock icon
  "Rs 33,500".
- A quiet line: "Owed to you: Rs 12,000".
- A round violet "+" at the bottom right.

## 7. `recurring.png` · Recurring

Idea: payments in orbit. In the sky, one large fine ellipse, partly cropped,
with small glowing dots spaced along it, one per payment; the next one due is
brighter with the label "28 Dec".
- Back button, title "Recurring", large "+Rs 142,300", caption "each month".
- "Next up" card: play icon tile, "Video streaming", "Tomorrow · Monthly",
  "−Rs 2,850".
- Segmented control: "All" (selected), "Income", "Expenses".
- Rows with an icon, name, "Monthly · next 1 Jan", signed amount and a switch:
  "Salary" "+Rs 185,000" on; "House rent" "−Rs 35,000" on; "Gym" "−Rs 4,850"
  off, dimmed, with "Paused".
- A round violet "+" at the bottom right.

## 8. `wallets.png` · Wallets

Idea: one sky over all your money. Clouds only, and the total is the hero.
- Back button, title "Wallets", frosted transfer button (two arrows).
- "Total balance", large "Rs 316,410.50".
- One thin bar showing how the total is split, in three soft violet tones.
- Three wide wallet cards, stacked with space between, each with an outline icon
  tile, name, a second line and the balance: "Cash" "Everyday" "Rs 12,410.50";
  "Savings" "•••• 2435" "Rs 162,000"; "Current" "•••• 118" "Rs 142,000" with a
  small "Default" chip.
- Two buttons: a violet pill "Transfer" and a round "+".
- Caption "3 of 10 wallets".

## 9. `categories.png` · Categories

- Short sky, clouds only. Back button, title "Categories", caption "Colours and
  icons for your spending".
- Segmented control: "Expenses" (selected), "Income".
- A three-column grid of square tiles, each with a large soft-3D icon (56px) on a
  faint wash of its own colour and the name below: "Food", "Transport",
  "Shopping", "Bills", "Health", "Entertainment", "Education", "Travel", "Gifts",
  "Home", "Pets", and a last dashed tile with "+" and "New".

## 10. `bank-sms.png` · From bank SMS

- Short sky, clouds only. Back button, title "From bank SMS", caption "Read on
  this phone, never sent anywhere".
- A card with two switches, both on: "Read bank SMS"; "Add automatically" with
  "To wallets linked to a bank".
- "3 to review" with "Ignore all" on the right.
- Rows with a plain rounded tile holding the letter "A" or "B", title, second
  line, signed amount, and a small violet "Add" pill: "Card payment" "Bank A ·
  •••• 2435 · 9:20 AM" "−Rs 6,840"; "Transfer in" "Bank B · •••• 118 · 8:02 AM"
  "+Rs 25,000"; "Online payment" "Bank A · •••• 2435 · Yesterday" "−USD 5.00"
  (the only non-rupee amount in the set).

## 11. `notifications.png` · Notification settings

- Short sky with a few more stars than usual (dark) or fine wisps (light). Back
  button, title "Notifications", caption "Only what is worth knowing".
- One card, four rows with an outline icon, title, second line and control:
  "Daily reminder" "A nudge to add today's spending" switch on; "Time" "8:00 PM";
  "Budget alerts" "At 80% and 100%" switch on; "Monthly report" "On the first
  day you open Costly" switch on.
- Under it a preview: a frosted phone notification with a small half moon,
  "Budget alert", "You have used 80% of December's budget."

## 12. `add-expense.png` · Add expense

Idea: a sheet pulled up over the Home sky. The dimmed, blurred moon and clouds
show above it. The sheet covers the lower 82%, radius 32 at the top, with a
small handle. The sheet is solid and calm; the keypad is the hero.
- "Add expense" and a small "Scan" pill; a segmented control "Expense"
  (selected), "Income".
- Large centred "Rs 1,250" with a thin violet cursor.
- Two half-width pills: "Today" and "Details"; a field with "Café".
- "After this: Rs 28,160 left" with a tiny moon-phase disc.
- A borderless number pad: 1 to 9, "." , 0, backspace, with big digits and no
  boxes.
- A violet pill button "Next".

## 13. `add-category.png` · Add expense, step two

The same sheet.
- A chip at the top: "Rs 1,250 · Café" with a back arrow.
- "What was it for?" A four-column grid of soft-3D category icons with names:
  "Food" (selected, violet ring), "Transport", "Shopping", "Bills", "Health",
  "Entertainment", "Education", "Other".
- "Paid from": pills "Cash" (selected), "Savings", "Current".
- A violet pill button "Save expense".

## 14. `setup.png` · First launch

Idea: the moon rises. A full-height sky; a large full moon, centred, half risen
above a bank of clouds in the middle of the screen. The most beautiful screen in
the set, with very little text.
- "Welcome to Costly", "Your money stays on this phone. No account, no
  servers."
- Three small dots, the first one long.
- A violet pill button "Get started", and under it a text button "Restore from
  a backup".

---

## Corrections after the first four pages

`activity.png`, `analytics.png`, `profile.png` and `budget.png` are approved for
style: match them. For the remaining pages:
- **No Costly logo or wordmark** on any page except `setup.png` text.
- Pages 5 to 11 start with a 44px frosted **back button at the far left** of the
  header, any action button at the far right, and the page title below the back
  button, left aligned. No search, bell or avatar.
- Pages 5 to 14 have **no navigation bar**.
- Red and green only for signed amounts; other amounts stay in neutral ink.
- Small moon-phase discs are real phases (a curved shadow line), never pie
  slices.
