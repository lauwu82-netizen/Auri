# Genera pets/auri.png: la mascota Auri en 8-bit (cuerpo redondo sin cuello, sin brazos, piernitas cortas, antena, orejas, cola).
# 4 cuadros de 16x16: 0 quieta, 1 y 2 caminando (levanta una piernita), 3 durmiendo.
from PIL import Image
C = {'.': None, 'O': (74, 48, 120), 'P': (154, 112, 214), 'B': (238, 226, 252), 'I': (239, 184, 215), 'A': (241, 191, 220),
     'E': (73, 54, 91), 'N': (191, 114, 159), 'M': (96, 71, 112), 'W': (255, 255, 255)}
BODY = [
 ".......AA.......",
 ".......AA.......",
 "..O....OO....O..",
 "..OO...OO...OO..",
 ".OOIO..OO..OIOO.",
 ".OPIIOOOOOOIIPO.",
 ".OPPPPPPPPPPPPO.",
 ".OPPPPPPPPPPPPO.",
 ".OPBBBBBBBBBBPO.",
 ".OPBBEBBBBEBBPO.",
 ".OPBBEBBBBEBBPO.",
 ".OPBBBBNNBBBBPO.",
 ".OPPBBMBBMBBPPO.",
 "..OOPPPPPPPPOO..",
]
TAIL = [(0, 11), (0, 12), (0, 13), (1, 14)]
SLEEP = [
 "................",
 "................",
 "................",
 "................",
 "................",
 "................",
 ".......AA.......",
 "..O....OO....O..",
 "..OIO.OOOO.OIO..",
 ".OOIOOOPPOOOIOO.",
 ".OPPPPPPPPPPPPO.",
 ".OPBBBBBBBBBBPO.",
 ".OPBEEBNNBEEBPO.",
 ".OPPBBBBBBBBPPO.",
 ".OOPPPPPPPPPPOO.",
 "..OOOOOOOOOOOO..",
]
def frame(rows, legs, dy=0, tail=True):
    g = [['.'] * 16 for _ in range(16)]
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch != '.' and 0 <= y - dy < 16: g[y - dy][x] = ch
    if tail:
        for x, y in TAIL: g[y - dy][x] = 'O'
    for (x0, h) in legs:
        for y in range(16 - h, 16):
            g[y][x0] = g[y][x0 + 1] = 'O'
    return g
frames = [frame(BODY, [(4, 2), (10, 2)]), frame(BODY, [(4, 1), (10, 2)], dy=1), frame(BODY, [(4, 2), (10, 1)], dy=0),
          frame(SLEEP, [], tail=False)]
# caminar: el cuadro 1 sube un pixel el cuerpo y levanta la pierna izquierda; el 2 levanta la derecha
im = Image.new('RGBA', (64, 16), (0, 0, 0, 0))
for f, g in enumerate(frames):
    for y in range(16):
        for x in range(16):
            c = C[g[y][x]]
            if c: im.putpixel((f * 16 + x, y), (*c, 255))
im.save('pets/auri.png')
bg = Image.new('RGBA', im.size, (240, 236, 250, 255)); bg.alpha_composite(im)
bg.resize((640, 160), Image.NEAREST).convert('RGB').save('/tmp/claude-0/-home-claude/3a5fc673-44e4-5464-916e-20782bcf49c3/scratchpad/auri_v.png')
