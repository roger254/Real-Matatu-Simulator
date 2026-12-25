"""The four signs the game's letters lack: two arrows and two stars. Drawn here from scratch, so nobody else's font is in the game.
Phones and computers borrow missing signs from their own fonts, but a browser has none to lend. Run: pip install fonttools; python3 art_source/signs_font.py"""
import math
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen

def shape(*rings):
    pen = TTGlyphPen(None)
    for ring in rings:
        pen.moveTo(ring[0])
        for p in ring[1:]: pen.lineTo(p)
        pen.closePath()
    return pen.glyph()

def star(r, mid=(450, 340), back=False):
    p = [(round(mid[0] + math.sin(i * math.pi / 5) * (r if i % 2 == 0 else r * .42)), round(mid[1] + math.cos(i * math.pi / 5) * (r if i % 2 == 0 else r * .42))) for i in range(10)]
    return p[::-1] if back else p

left = [(60, 350), (390, 680), (390, 440), (840, 440), (840, 260), (390, 260), (390, 20)]
up = [(450, 740), (780, 410), (540, 410), (540, -40), (360, -40), (360, 410), (120, 410)]
glyphs = {'.notdef': shape(), 'left': shape(left), 'up': shape(up), 'star': shape(star(430)), 'hollow': shape(star(430), star(290, back=True))}
f = FontBuilder(1000, isTTF=True)
f.setupGlyphOrder(list(glyphs))
f.setupCharacterMap({0x2190: 'left', 0x2191: 'up', 0x2605: 'star', 0x2606: 'hollow'})
f.setupGlyf(glyphs)
f.setupHorizontalMetrics({n: (900, g.xMin if n != '.notdef' else 0) for n, g in f.font['glyf'].glyphs.items()})
f.setupHorizontalHeader(ascent=800, descent=-200)
f.setupNameTable({'familyName': 'Matatu Signs', 'styleName': 'Regular'})
f.setupOS2(sTypoAscender=800, sTypoDescender=-200, usWinAscent=800, usWinDescent=200)
f.setupPost()
f.save('assets/fonts/signs.ttf')
