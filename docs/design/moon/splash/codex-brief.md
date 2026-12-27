# Costly · Loading page — Codex brief

Costly is a personal finance app. Its Home is a moonlit sky: a pearl and violet
moon that shows how much of the month's budget is left. The loading page still
has the old look (a logo on a flat background, an orbit ring, a small line
chart, a progress bar). Redraw it as the first moment of that same night.

Use the built-in image generation tool only. No HTML, SVG, canvas or code.

## Look at these first

| File | Use it for |
|---|---|
| `docs/design/moon/pages/ref-home-dark.png`, `ref-home-light.png` | Home, the page that opens right after this one. Same moon, sky, clouds, light |
| `docs/design/moon/ref-moon.png` | The moon itself: match it exactly |
| `docs/design/moon/pages/setup.png` | The level of beauty and the quiet type |
| `docs/design/moon/sky_dark.png`, `sky_light.png`, `clouds_front.png`, `clouds_back.png` | The painted layers the app already has |
| `assets/images/logo_dark.png`, `assets/images/app_icon.png` | The real Costly mark. Copy its shape and colours faithfully |

## The idea: the moon is the loading bar

There is no bar, spinner, ring or percentage. A large moon hangs in the centre
of the sky. When the app opens it is a thin bright crescent; as the data loads,
the light sweeps across until it is full. Then the moon glides up to the right
and becomes the moon on Home. One moon, one movement, from opening the app to
using it.

## The settled page (portrait phone, 9:19.5)

From top to bottom:

1. **Sky, full height.** Dark theme: violet-black #0B0B14 at the very top and
   bottom, midnight violet behind the moon, about fifteen tiny soft stars, most
   of them in the upper half. Light theme: early morning, lavender-blue #B4BEF0
   at the top through lilac to #F7F6FA at the bottom, no stars, only fine wisps.
2. **The moon**, centred, its middle at 36% of the height, 52% of the width
   across. Pearl and violet, real soft craters, brightest at the glowing left
   rim, with a wide, gentle halo. The lit side is on the LEFT, the shadow line
   is a soft craggy curve, and the dark side is still faintly visible, never a
   cut-out.
3. **A bank of silky clouds**, moonlit from above, crossing just under the moon
   from edge to edge and hiding the lowest tenth of it. They melt into the page
   below, with no line or edge.
4. **The Costly mark and name**, centred at 66%: the app's mark, 44px, no tile
   or box behind it, and beside it "Costly" in a bold geometric sans, about
   34px, white on dark, near-black on light. Mark and name sit on one line, as
   in the Home header, only larger.
5. "Your money. Your control." 15px, at 75% strength, 10px below.
6. **One quiet status line** near the bottom, 64px above the edge, the words
   "Loading your finances", 13px, at 60%
   strength. Nothing else down there.

Generous empty space. Calm, precious, a little cinematic; never busy.

**Never:** progress bars, spinners, rings, orbits, charts, percentages, dots,
buttons, cards, a second moon, lens flares, neon, gold, a logo tile, uppercase
wide-spaced lettering, device frames, hands.

## Output (save all in `docs/design/moon/splash/`)

1. **`splash.png`** — landscape 3:2, two phone screens side by side on a plain
   #8C88A0 board: the dark theme on the left, the light theme on the right, both
   settled with the moon at about 60% lit. Same layout in both.
2. **`splash-frames.png`** — landscape 3:2, four small phone screens in a row,
   dark theme, the same page at four moments, moon in the same place and size in
   the first three:
   - *Opening:* almost black, a hair-thin crescent and its glow, three stars, no
     text yet.
   - *Rising light:* the moon about 35% lit, clouds and stars fading in, mark and
     name appearing.
   - *Ready:* a full moon at its brightest, clouds lit from above, all text.
   - *Handing over:* text gone, the moon now smaller, at the upper right, partly
     off the right edge, exactly where Home has it, clouds sinking.
3. **`sky-tall-dark.png`** and **`sky-tall-light.png`** — portrait, the tallest
   size available: ONLY the full-height sky from point 1, as background artwork
   for the app. No moon, no halo, no stars, no big clouds, no text. A smooth,
   quiet gradient with a hint of far, thin cloud, slightly lighter around the
   place behind the moon (36% from the top), ending in exactly #0B0B14 (dark) or
   #F7F6FA (light) at the bottom. No banding.

`splash.png` is the most important. Look at it critically beside the Home
reference and regenerate (up to four attempts) if the moon differs from Home's,
the Costly mark is wrong or misspelled, or anything on the "never" list appears.

---

## Result

`splash.png` is the approved page. `splash-frames.png` is right about the
movement but draws a wrong logo in frames 2 and 3: the app uses the real mark.
The two skies ship as `assets/images/home/moon_splash_{dark,light}.webp` (faded
to the exact page colour at the foot). The moon, stars and clouds are painted
live by Home's own code, not taken from these images.
