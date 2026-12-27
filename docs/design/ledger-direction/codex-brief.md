# Costly · Ledger home concept — Codex brief

You are the visual designer for **Costly**, a local-only personal-finance app
for Android, built for Sri Lanka (currency **Rs / LKR**). Draw ONE concept
image: the app's **Home screen** in a brand-new direction called **Ledger**.

Use your built-in image generation tool only. Do not write HTML, SVG, canvas
or Python to draw it, do not use any design tool that needs a sign-in, and do
not edit any code in this repository. If you cannot generate images, stop and
say so instead of producing anything else.

Read `docs/design/ledger-direction/direction.md` first: it holds the rules.
The summary below is what the image must show.

## Output

- Save as `docs/design/ledger-direction/home.png`.
- Portrait, about 1024 × 1536 (2:3). The phone screen fills the canvas edge
  to edge: no device frame, no hands, no desk, no background scene.
- Light theme only. Crisp, flat-lit, high-fidelity UI, as a real app
  screenshot would look; legible text.

## The idea

Home is a **till receipt**. Cool white thermal paper, charcoal printed ink,
and Costly's purple used only as a fill on the main action and as a rubber
stamp. It must look nothing like a dark, glassy, aurora fintech app: no
glass, no blur, no glow, no gradients, no 3D cards.

## Look

- Background `#EEF0F3` (cool grey-white, NOT cream, NOT beige).
- Cards are white paper `#FFFFFF`, 1px `#E2E4EA` edge, very soft cool
  shadow, radius ~18. The balance receipt has a **zig-zag perforated bottom
  edge**; wallet tickets have two small half-circle notches on their sides.
- Lists are separated by faint **dotted** rules, not solid lines.
- Ink: primary `#16161C`, secondary `#5B5D68`. A geometric sans (like
  Geist / Inter) with tabular figures. **Sentence case only; no uppercase
  tracked labels.**
- Purple `#7046B8`: the Expense button fill, the active tab underline, and
  ONE stamp: a slightly rotated rounded-rectangle outline with a faint
  ink-bleed edge reading "51% used".
- Money colours: expenses `#B93A43` with "−", income `#13775C` with "+".
- Category icons sit on small **die-cut stickers** (round, white 2px keyline,
  tiny shadow), each tilted a few degrees.

## Content, top to bottom (use exactly this text)

1. Android status bar "9:41".
2. Header: the wordmark "Costly" in ink with a tiny purple stamp-like mark
   before it; on the right a search icon, a bell, and a round avatar "S".
3. "Good morning, Sakitha".
4. **Balance receipt card**: small "Total balance"; the figure
   "Rs 316,410.50" large (the ".50" smaller); a pill "This month ▾" on the
   right; "↑ +4.2% vs last month" (the percentage in green); a thin pen-drawn
   line chart across the card ending in a small ink dot at the right; at the
   foot two till lines: "In" … "+Rs 185,000" and "Out" … "−Rs 30,590",
   separated by a dotted rule; zig-zag perforation along the bottom.
5. Five round actions with labels under them: **Expense** (purple filled
   circle with "+"), **Income**, **Budget**, **Recurring**, **More** (white
   paper circles with ink icons).
6. "Wallets" heading with "Transfer" on the right; a sideways row of notched
   paper tickets: "Cash · Rs 12,400", "Savings · •••• 2435 · Rs 142,000",
   and a third ticket cut off at the screen edge.
7. "Monthly budget" strip: "Rs 30,590 / Rs 60,000", a dotted progress rule
   about half filled in purple, "Rs 29,411 left · 4 days to go", and the
   purple "51% used" stamp on the right.
8. "Recent activity" with "See all →"; under a small "Today" date line,
   receipt lines, each with a sticker icon, a name, a grey second line, and
   the signed amount on the right:
   - grocery-basket sticker · "Supermarket" · "Food · 9:20 AM" · "−Rs 6,840"
   - tuk-tuk sticker · "Tuk-tuk ride" · "Transport · 8:05 AM" · "−Rs 920"
   - under "Yesterday": coin sticker · "Salary" · "Income · 12:00 PM" ·
     "+Rs 185,000"
9. Bottom navigation as a white paper bar with a top hairline: Home,
   Activity, Analytics, Profile (icon over label); Home active with a short
   purple ink underline.

## Do not

- No real brand logos or names (no banks, shops or card networks).
- No cream or beige paper, no dark mode, no purple gradients, no glass.
- No lorem ipsum, no misspelled or garbled text, no extra screens.
