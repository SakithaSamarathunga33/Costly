# Aurora rollout — build brief (for agents converting screens)

Costly is a Flutter app (provider, local-only). Home and Activity are already
built in the **Aurora** design. You are converting more screens to match the
concept boards in this folder. Read `CLAUDE.md` (Design System, Accessibility,
Key Screens) and `codex-brief.md` section 2 (the Aurora rules) first.

## Building blocks that already exist — use them, do not re-create them

| Widget | File | Use |
|---|---|---|
| `AppScaffold(aurora: AuroraPageHeader(...), body: ...)` | `lib/widgets/layout/app_scaffold.dart` | Pushed screens: replaces `topBar:`. The header sits on the aurora artwork, the body scrolls on the sheet below. |
| `AuroraPageHeader(title, subtitle \| figure + figureCaption, actions)` | `lib/widgets/layout/aurora_page_header.dart` | The short header: frosted back button, title, one line or a key figure ("Rs 82,400" + "left"). Actions are `CircleIconButton(icon:, label:, glass: true, onTap:)`. |
| `AuroraHero(child:)` | `lib/widgets/layout/aurora_backdrop.dart` | Tab screens with their own scroll view (see `lib/screens/transactions_history.dart`, Activity, and `home_dashboard.dart`). |
| `GlassStatChip` | `lib/widgets/money/glass_stat_chip.dart` | Frosted money chips on the aurora. |
| `CircleIconButton(glass: true)` | `lib/widgets/layout/app_top_bar.dart` | Frosted round buttons on the aurora. |
| `SectionHeader` | `lib/widgets/layout/section_header.dart` | Sentence-case 17pt section titles (never uppercase tracked labels). |
| `AppCard`, `CategoryIcon`, `BankLogo`, `ShopLogo`, `SegmentedToggle`, `Tappable` | `lib/widgets/...` | As today. |

## Rules

- Match the board's **layout and hierarchy**, not its invented content. Keep
  every real feature, control, wording and behaviour of the screen; do not add
  features the board invented (no "Quiet hours", "Weekly summary", "Lent").
  Never claim backups are encrypted (they are not).
- Group related rows in ONE card with hairline dividers instead of a heavy card
  per row, where the board does and the screen's interactions allow it.
- Text on the aurora: primary ink, or primary at 75% (`textPrimary
  .withValues(alpha: 0.75)`), never `textSecondary`.
- Green/red only for money (signed); over budget is `danger` + icon + word;
  destructive buttons stay red (`danger`), not purple.
- Accessibility: `Tappable` for taps, labels on every control, no overflow at
  2x text (wrap or `FittedBox` money), hit areas ≥ 44.
- Do NOT edit shared files: anything under `lib/widgets/layout/`, `lib/theme/`,
  `lib/widgets/money/`, `CLAUDE.md`, `pubspec.yaml`, other screens. If you need
  a shared change, describe it in your report instead.
- Do not commit, and do not run the app or an emulator (others share it).

## Process

1. Look at your board PNG(s) and the current screen file(s).
2. Convert: header to the Aurora header, content into the board's grouping.
3. Update tests that assert the old header/text; add a test for anything new.
4. Run `flutter analyze` and `flutter test` on the test files for your screens,
   plus `test/screens/screen_layout_test.dart` and
   `test/widgets/text_scale_overflow_test.dart` (both check 2x text). Another
   agent may hold the Flutter lock briefly; wait and retry.
5. Report: files changed, what you matched from the board, what you kept from
   the app on purpose, test results, and any shared change you need.
