# Costly · Moonlit category icons — Codex brief

Costly is a personal finance app. Every page now sits under a moonlit sky:
a pearl and violet moon, soft clouds, calm type. Its category icons are still
bright plastic toys in primary colours and look like they come from another
app. Draw a new set that belongs to the moon.

Use the built-in image generation tool only. No HTML, SVG, canvas or drawing
code. (Code is fine for checking sizes and transparency.)

## Look at these first

| File | Use it for |
|---|---|
| `docs/design/moon/ref-moon.png` | The material and light: pearl, violet, soft, brightest at a glowing upper-left rim |
| `docs/design/moon/pages/ref-home-dark.png`, `ref-home-light.png` | The world the icons live in, both themes |
| `docs/design/moon/pages/categories.png` | Where they are used largest. Take the size and calm, NOT the bright toy look |
| `docs/design/aurora-system/icons-sheet-alpha.png` | The OLD set. It shows which object each name means. Do not copy its style, and note its fault: most icons are cut off flat at the bottom |

## The look: "moonstone"

Small, precious objects carved from moonstone and satin glass, photographed in
moonlight.

- **Material.** Smooth satin, slightly translucent, like polished moonstone or
  frosted glass. Not clay, not shiny plastic, not metal, not paper.
- **Light.** One cool moon, upper left, the same for every icon: a crisp
  pearl-white rim along the upper-left edges, a soft sheen across the top
  faces, and a gentle deep-violet shade (#3A2D66) on the lower right. The rim
  is on the object itself: nothing glows outside its outline.
- **Colour.** Each icon is about 60% pearl-lavender (#F4F0FF to #C9BCEB) and
  40% ONE accent hue from the list below, used for its main part. Colours are
  dusky and luminous, as things look at night, never primary-bright.
- **Shape.** Chunky, simple, rounded, very few parts. It must be recognised at
  26 pixels: one clear silhouette, no thin lines, no tiny details, no text.
- **View.** All from the same gentle three-quarter angle, slightly from above.
  Symmetrical signs (heart, wifi, dots) face straight on.
- **Both themes.** Each one is shown on a very dark tile (#1B1530) and on a
  pale tile (#F1EAFB). Pearl parts need enough violet shading at their edges to
  stay visible on the pale tile, and the shaded side must not vanish on the
  dark one.

**Never:** cut-off or flat-cropped objects, faces, brand marks, currency
symbols, letters (except the one P below), ground shadows, a tile, circle or
plate behind the icon, glow or sparkles outside the outline, stars or moons
added to objects.

## Output

Square sheets, 3 columns × 3 rows, highest resolution available, on a **real
transparent background**. One icon centred in each cell, no labels, no lines.
**Every icon is complete, with empty space all round it: it fills at most 68% of
its cell in each direction**, and all look the same visual size. Save in
`docs/design/moon/icons/`. If the tool cannot give transparency, use one flat
pure #FF00FF background with nothing magenta in the icons and say so.

### Sheet 1 — `sheet-1.png` (the style anchor; every other sheet copies it)

1. `restaurant` — a round plate with a fork and knife beside it. Violet.
2. `directions_car` — a small rounded car. Moonlit blue.
3. `shopping_cart` — a shopping cart. Warm amber-orange.
4. `receipt_long` — a paper bill, gently curled at the top, with three thick
   lines. Pale gold.
5. `sports_esports` — a game controller. Dusky pink.
6. `local_hospital` — a rounded first-aid case with a cross. Rose.
7. `school` — a graduation cap with a tassel. Indigo.
8. `flight` — an aeroplane, climbing to the upper right. Sky blue.
9. `more_horiz` — a rounded pebble with three dots. Silver-violet.

### Sheet 2 — `sheet-2.png`

1. `payments` — a banded stack of banknotes, no symbols. Soft jade.
2. `work` — a briefcase. Violet.
3. `trending_up` — three rising blocks with an arrow over them. Teal.
4. `card_giftcard` — a gift box with a bow. Dusky pink.
5. `shopping_bag` — a carrier bag with two handles. Amber-orange.
6. `movie` — a clapperboard, slightly open. Indigo.
7. `bolt` — a lightning bolt. Pale gold.
8. `home` — a small house with a door and a chimney. Violet.
9. `pets` — a paw print. Rose.

### Sheet 3 — `sheet-3.png`

1. `fitness_center` — a dumbbell. Indigo.
2. `coffee` — a cup on a saucer. Amber.
3. `wifi` — three thick wifi arcs and a dot. Sky blue.
4. `phone_android` — a mobile phone, standing. Blue.
5. `laptop` — an open laptop. Violet.
6. `brush` — a paintbrush. Dusky pink.
7. `music_note` — a double music note. Violet.
8. `child_care` — a baby bottle. Sky blue.
9. `checkroom` — a T-shirt on a hanger. Rose.

### Sheet 4 — `sheet-4.png`

1. `local_gas_station` — a fuel pump with its hose. Amber-orange.
2. `local_parking` — a rounded sign with a bold P. Blue.
3. `build` — a spanner. Silver-violet.
4. `savings` — a piggy bank with a coin above the slot, no face details beyond
   an ear and snout. Dusky pink.
5. `attach_money` — a stack of plain coins, no symbols. Pale gold.
6. `account_balance` — a bank building with columns. Indigo.
7. `store` — a small shop with a striped awning. Amber-orange.
8. `favorite` — a heart. Rose.
9. `sports_soccer` — a football. Silver-violet.

### Sheet 5 — `sheet-5.png` (six icons; the last row stays empty)

1. `cake` — a cake with one candle. Dusky pink.
2. `local_laundry_service` — a washing machine. Sky blue.
3. `book` — a closed book with a ribbon. Indigo.
4. `handyman` — a toolbox. Amber-orange.
5. `psychology` — a brain, simplified to a few smooth folds. Violet.
6. `smart_toy` — a friendly robot head with an antenna and two plain round
   eyes. Blue.

---

## Corrections after the first sheet 1

The first attempt (not kept) had the right shapes, calm and completeness. Keep those.
Change the material and light, which came out flat, dusty and one-coloured:

- **Two materials in every icon.** A luminous PEARL part (near white #FBF8FF at
  its brightest, lavender #CDBFF0 in shade) and an ACCENT part in the icon's one
  hue. Both must be plainly visible at 26 pixels. For sheet 1: pearl plate with
  violet cutlery; blue car with pearl windows, bumper and hubs; amber basket
  with a pearl handle and wheels; pearl bill with gold lines and a gold curl;
  pearl controller with pink pads and grips; rose case with a pearl cross and
  handle; indigo cap with a pearl tassel and band; pearl aeroplane with sky-blue
  wings and tail; pearl pebble with three violet dots.
- **More light.** The accent hues are clearer and more luminous, like lit gems
  (violet #9B7BEA, blue #6FA8F5, amber #F2A65A, gold #F0C766, pink #EC8FC0, rose
  #F0859B, indigo #7F86EE, sky #6CC3F2, jade #5FCFA4, teal #56CFC4), never grey
  or chalky. Still not primary plastic.
- **A real moonlit rim.** A crisp, near-white edge light along the whole
  upper-left side of every part, a smooth bright sheen on top, and a deep
  violet shade at the lower right, so each icon has strong depth.
- **Chunkier.** Thicker, rounder parts and fewer of them: a cart basket with
  three or four fat bars, a controller with one cross pad and two buttons, an
  aeroplane with no more than three windows.
- **`more_horiz`** is a plain rounded pebble or lozenge. No tail, never a speech
  bubble.
- **Size.** The widest part of any icon is at most 68% of its cell, including
  the car, the aeroplane and the controller.
- **Clean alpha.** Outside the icons the image is fully transparent (alpha 0),
  with no haze or coloured fringe.

---

## Sheet 1 is approved: copy it exactly

`sheet-1.png` is the anchor for sheets 2 to 5. Same material, light, camera
angle, chunkiness and pearl + one accent split, so all five sheets look made on
the same day. One change: draw each icon LARGER, its longer side 58-66% of the
cell, still with clear empty space all round. Every icon needs a plain pearl
part and a plain accent part (`payments`: jade notes, pearl band; `favorite`:
rose heart, pearl sheen and rim; `wifi`: sky arcs, pearl dot; `bolt`: gold with
a pearl edge face; `pets`: rose pads on pearl; `build`: silver-violet jaw, violet
grip; `sports_soccer`: pearl with violet patches; `more` as in sheet 1).
Colours are never brighter than sheet 1; slightly softer is welcome.
