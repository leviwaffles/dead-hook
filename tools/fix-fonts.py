"""Freezes variable fonts to one weight and merges overlapping outlines so TextMesh can extrude them."""
from fontTools.ttLib import TTFont; from fontTools.varLib import instancer; from fontTools.ttLib.removeOverlaps import removeOverlaps
for n, ax in {'Tilt': {'XROT': 0, 'YROT': 0}, 'Oswald': {'wght': 600}, 'Overpass': {'wght': 700}, 'Monoton': None, 'Limelight': None, 'SpecialGothic': None}.items():
    f = TTFont(f'assets/fonts/{n}.ttf')
    if ax and 'fvar' in f: f = instancer.instantiateVariableFont(f, ax)
    removeOverlaps(f, ignoreErrors=True); f.save(f'assets/fonts/{n}.ttf')
