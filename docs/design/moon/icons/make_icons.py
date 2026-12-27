"""Cuts the Codex sheets into assets/icons/*.webp, all graded the same way.

Run from the repo root: python docs/design/moon/icons/make_icons.py
Needs Pillow, numpy and scipy.
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

HERE = Path(__file__).parent
SHEETS = {
    1: 'restaurant directions_car shopping_cart receipt_long sports_esports '
       'local_hospital school flight more_horiz',
    2: 'payments work trending_up card_giftcard shopping_bag movie bolt home '
       'pets',
    3: 'fitness_center coffee wifi phone_android laptop brush music_note '
       'child_care checkroom',
    4: 'local_gas_station local_parking build savings attach_money '
       'account_balance store favorite sports_soccer',
    5: 'cake local_laundry_service book handyman psychology smart_toy',
}
SIZE = 256


def grade(rgb):
    """Moonlight: calmer colour, and shade that turns violet, not grey."""
    lum = (rgb * [0.299, 0.587, 0.114]).sum(-1, keepdims=True)
    calm = lum + (rgb - lum) * 0.80
    # Lift towards pearl a little, then tint the darker half violet.
    calm = calm + (np.array([244, 240, 255]) - calm) * 0.07
    shade = np.clip(1 - lum / 150, 0, 1) * 0.28
    return np.clip(calm + (np.array([88, 66, 160]) - calm) * shade, 0, 255)


def cut(cell):
    a = cell[..., 3].astype(float)
    # Drop the haze and stray flecks: keep the real parts of the icon.
    labels, n = ndimage.label(a > 40)
    sizes = ndimage.sum(np.ones_like(a), labels, range(1, n + 1))
    keep = np.isin(labels, 1 + np.flatnonzero(sizes > sizes.max() * 0.02))
    a = np.where(ndimage.binary_dilation(keep, iterations=2), a, 0)
    a = np.clip((a - 16) * 255 / 224, 0, 255)
    ys, xs = np.nonzero(a > 8)
    edge = min(ys.min(), xs.min(), a.shape[0] - 1 - ys.max(),
               a.shape[1] - 1 - xs.max())
    out = np.dstack([grade(cell[..., :3].astype(float)), a]).astype('uint8')
    icon = Image.fromarray(out[ys.min():ys.max() + 1, xs.min():xs.max() + 1])
    # The longer side fills the canvas; the tile gives the margin.
    scale = (SIZE - 8) / max(icon.size)
    icon = icon.resize([round(v * scale) for v in icon.size], Image.LANCZOS)
    canvas = Image.new('RGBA', (SIZE, SIZE))
    canvas.paste(icon, ((SIZE - icon.width) // 2, (SIZE - icon.height) // 2))
    return canvas, edge


for number, names in SHEETS.items():
    path = HERE / f'sheet-{number}.png'
    if not path.exists():
        continue
    sheet = np.array(Image.open(path).convert('RGBA'))
    h, w = sheet.shape[0] // 3, sheet.shape[1] // 3
    for i, name in enumerate(names.split()):
        r, c = divmod(i, 3)
        icon, edge = cut(sheet[r * h:(r + 1) * h, c * w:(c + 1) * w])
        icon.save(Path('assets/icons') / f'{name}.webp', quality=90, method=6)
        print(f'{name:22} margin in its cell: {edge}px'
              f'{"  <- TOUCHES THE EDGE" if edge < 4 else ""}')
