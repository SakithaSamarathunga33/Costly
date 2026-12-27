# Costly · Moon Home artwork — Codex brief

Costly is a personal finance app. Its Home screen shows a moon in a cloudy
sky: the moon slowly rotates and wanes as the month's budget is spent. The app
draws the rotation, the shadow, the drift and all text itself, so every image
here is a clean, empty layer. Use the built-in image generation tool only.

References (look at them first):
- `docs/design/moon/ref-moon.png`: the approved moon. Match its surface detail.
- `docs/design/Costly Finance Dashboard Under Moonlight.png`: dark Home.
- `docs/design/Pastel Lavender Finance Dashboard.png`: light Home.

Shared style: photorealistic, cinematic, serene, expensive. Light from the
upper right. Very smooth gradients, no banding, fine natural detail. Violet and
lavender only. One image per file, never a collage. No text, logos, watermark,
phone, interface, frame, people, birds, planets or lens flare in any image.

## 1. `moon_map.png` · landscape 2:1 (or the widest available)

A flat equirectangular (cylindrical projection) texture map of the ENTIRE
moon surface, the kind wrapped around a 3D sphere. The surface fills the whole
rectangle from edge to edge: no circle, no globe, no black background, no
border.
- Same look as `ref-moon.png`: crisp craters of many sizes, two or three
  bright ray systems, dark smooth lunar seas grouped mostly in the central
  half, brighter cratered highlands elsewhere.
- Perfectly flat, even light over the whole map: no day/night side, no shadow
  gradient, no vignette, no rim darkening.
- Neutral to cool silver grey, medium contrast, no blown-out whites.
- The far left and far right edges continue into each other, so the map wraps
  without a seam. The top and bottom strips are plain, low-detail highland.
- No grid lines, labels or map markings.

## 2. `sky_dark.png` · portrait (tallest available, ideally 9:16)

A calm tropical night sky with moonlit clouds.
- Sky: #0A0812 at the top into midnight violet #1C1238. A soft, wide pool of
  violet light #3A2468 on the right of the upper third, open sky, no clouds.
- Clouds: a wide bank of soft, layered, volumetric clouds across the full
  width, from about one third down to the middle. Taller and more detailed on
  the right, low and wispy on the left. Shadows #2A1A4E, body #6E58A8, fine
  silver-lavender #C9BCEB highlights on the upper right edges.
- Keep clear: the upper left is dark, smooth and empty (white text sits
  there). Below the middle the clouds dissolve like mist into flat #0A0812;
  the bottom third is completely plain.
- No moon, stars, lightning, storm, horizon, land or water.

## 3. `sky_light.png` · portrait, same size as 2

The same scene in early morning. Use the finished `sky_dark.png` as the
reference and keep its cloud shapes and positions.
- Sky: #B4BEF0 at the top, through #CBD0F6 into lilac #E3D9F5; slightly deeper
  lavender #A6B0E8 on the right of the upper third, open sky.
- Clouds: shadows #B9B6E2, body #E6E1F8, clean white highlights on the upper
  right edges.
- Keep clear: the upper left is bright, smooth and empty (dark text sits
  there). Below the middle the clouds dissolve into flat #F7F6FA; the bottom
  third is completely plain.
- No moon, sun, stars, orange, yellow, horizon, land or water.

## 4. `clouds_front.png` · landscape (widest available)

One long horizontal bank of soft, fluffy, layered clouds on pure solid black
#000000, across the full width through the vertical centre. The top and bottom
quarters are empty black. Mostly translucent, denser along the lower middle,
natural gaps, silky feathered wisps, lit from the upper right. Neutral white
and grey only. Edges fade gradually into black. Left and right edges match in
height, density and brightness so it can repeat.

## 5. `clouds_back.png` · landscape, same size as 4

Very thin, long, sparse high-altitude wisps like brushed silk on pure solid
black #000000, with large empty gaps. The top and bottom quarters are empty
black. Neutral white and grey only. Left and right edges match so it can
repeat. No fluffy clouds.

## 6. `moon_map_soft.png` · landscape 2:1 (replaces 1)

The first map was too realistic: grey, harsh, noisy. The new one must look
like the moon in the approved designs. Look closely at `ref-design-dark.png`
and `ref-design-light.png` (close-ups of that moon) before generating.

A flat equirectangular texture map of the ENTIRE surface of that moon, to be
wrapped on a sphere. The surface fills the whole rectangle: no circle, globe,
black background or border.
- **Feel:** a refined digital painting, dreamy, elegant, silky. Not a
  telescope or NASA photograph.
- **Surface:** smooth, porcelain-like pearl highlands with soft, cloudy tonal
  variation. Large, gentle, blurred-edge seas in mid lavender-violet, only
  moderately darker than the highlands, flowing into each other, spread
  around the whole map with calm areas between.
- **Craters:** few and delicate. A scattering of small, softly rounded
  craters with fine bright rims, a handful of medium ones, two or three small
  soft bright spots with short faint rays. No big starburst, no long streaks,
  no dense pitting, no gritty noise, no wrinkles or scratches.
- **Colour:** monochrome violet: pearl white #F4F0FF highlights, soft lavender
  #CFC4EC mid tones, muted violet #8F80BE for the deepest seas. No grey,
  brown, beige, black or pure white patches.
- **Light:** perfectly flat and even over the whole map: no day/night side,
  no shadow gradient, no vignette, no glow.
- The far left and far right edges continue into each other without a seam.
  Top and bottom strips are plain, smooth highland.
- No text, labels, grid lines or stars.
