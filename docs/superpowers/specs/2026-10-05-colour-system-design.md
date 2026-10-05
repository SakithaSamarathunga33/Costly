# Colour system: purple as accent — design

Sub-project 1 of 7 in the "Quiet Luxury Finance UI" redesign (colour system →
insight engine → Home → nav → Analytics Overview → Activity → Profile / My Plan).
This one changes colour tokens and where they are used. It does not change
layout; Home's new hierarchy, the nav's size and the Analytics Overview tab
belong to later sub-projects.

## Goal

Make purple the brand accent instead of the whole visual language: about 90%
of the interface neutral, purple only where something is active, primary or
signature. Expenses become a soft red so money in and money out read at a
glance.

## Decisions (picked visually in the brainstorm companion)

1. **Expense amounts: soft red everywhere** (option A). Lists, cards and
   analytics show expenses in a soft red with the "−" sign; income stays green
   with "+". Over budget keeps a stronger red plus an icon and a word.
2. **Purple amount: soft brand** (option B). Purple only on active and primary
   elements; the balance card keeps a pale lavender wash with a purple area
   chart as Costly's signature.

## Tokens (`lib/theme/app_colors.dart`)

| Token | Before | After | Contrast (text tokens) |
|---|---|---|---|
| `primary` (both themes) | `#6C43A8` | `#7046B8` | white on it 6.45:1 |
| `primaryContainer` light | `#EFE9F9` | `#EEE7F8` | fill only |
| `primaryContainer` dark | `#2A2140` | unchanged | fill only |
| `income` light | `#166E4E` | `#13775C` | 5.5:1 on white |
| `income` dark | `#34D399` | unchanged | — |
| `expense` light | `#D40008` | `#B93A43` | 5.6:1 on white |
| `expense` dark | `#FF6467` | `#FF8A8F` | 8.1:1 on `#14141F` |
| `danger` | `#D40008` / `#FF6467` | unchanged | over budget only |
| `washGradient` (new getter) | — | light `#FFFFFF → #EEE7F8`, dark `surface → #2A2140`, 135° | fill only |

The brief's own values are used as fills only where they fail as text:
`#D95B61` (3.7:1) and `#D99A27` (2.4:1) are not text colours. `#16856A`
(4.28:1 on the background) is replaced by `#13775C` for text.

`expense` and `danger` were the same colour; they are now separate so that a
red expense never dilutes the over-budget warning.

## Where purple is allowed

| Use | Treatment |
|---|---|
| Primary button, FAB, Add Expense quick action | solid `primary`, white label, no gradient |
| Active nav tab, selected segmented-toggle segment, selected chips and filters, strip-style category picker selection | `primaryContainer` fill + `lavender` ink (replaces the gradient fill) |
| Links ("See all"), focus ring | `lavender` ink |
| Balance chart line + area, budget bars under 80%, goal rings | data colour; rings keep `pillGradient` |
| Balance card | `washGradient` with dark ink (replaces `heroGradient` + white ink) |
| Splash, profile card aurora | unchanged (brand moments) |

Everything else goes neutral:

- Quick-action tiles other than Add Expense (solid `primary`) and Income
  (green tint) use `surfaceVariant`.
- Profile rows that default to the lavender tone use `surfaceVariant` with
  `textPrimary` glyphs. Rows with an explicit non-money tone (`info`, amber)
  keep their tinted tiles. Rows that used a money colour purely as a
  decorative tone move to category-pool tones run through `categoryTone`:
  `colors.expense` rows (Savings goals, App lock, Lock after) to rose,
  `colors.income` rows (Debts & loans, Currency) to teal, so red and green
  only ever mean money.
- Purple decorative tints in empty states, inputs, the search field, date
  field, tag field, filter banner and top bar go to `surfaceVariant` /
  `textSecondary`; their focused or selected state uses the
  `primaryContainer` + `lavender` pair.

## Expense amounts

`TransactionTile` currently forces expense amounts to `textPrimary`; it uses
`colors.expense` instead. `FinancialAmount` already maps `MoneyType.expense`
to `colors.expense`, so stat cards, summaries and analytics follow. The sign
("−" / "+") stays on every amount, so colour is never the only signal.

## Rules that change in CLAUDE.md

- "Expense amounts are foreground-coloured with a '−', not red" becomes
  "expenses are soft red (`expense`) with '−'; over budget is `danger` with an
  icon and a word".
- "One brand gradient per screen" becomes "no brand gradient on controls;
  the balance card uses `washGradient`, progress rings may use
  `pillGradient`".

## Testing

- `test/theme/contrast_test.dart`: `expense` and `income` reach 4.5:1 on
  `surface` and `background` in both themes; white on `primary` reaches 4.5:1.
- The existing neutral-temperature test (blue channel at or above red on light
  neutrals) stays.
- `flutter analyze` clean and the full suite green, including the 1x / 2x
  layout tests.
- Throwaway screenshot tests of Home, Activity and Profile in both themes to
  check the result by eye; deleted afterwards.

## Out of scope

Home layout (pulse row, insight card, quick-action arrangement), nav
dimensions, the Analytics Overview tab, Activity grouping, Profile / My Plan.
Features shown in the reference mockups that do not exist (Pro subscription,
Cloud Sync toggle, Default View / First Day of Week / Date and Number Format /
Country settings) are not part of any sub-project unless requested as
features.
