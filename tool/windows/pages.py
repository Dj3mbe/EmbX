"""What a title's page looks like, in numbers: its picture's place, the page's
colour, and any line or darker panel across it. $1...: saved pictures."""
import sys

import numpy

LIGHT = numpy.array([.2126, .7152, .0722])


def lines(light, share=.55):
    """Rows where most of the width gets lighter or darker at once, which text
    and posters don't do and the edge of a panel does."""
    steps = numpy.diff(light, axis=0)
    strong = numpy.where(numpy.abs(steps) >= 1.5, numpy.sign(steps), 0)
    down, up = (strong < 0).mean(axis=1), (strong > 0).mean(axis=1)
    most = numpy.maximum(down, up)
    return [(int(y) + 1, round(float(most[y]), 2), round(float(numpy.median(steps[y])), 1)) for y in numpy.where(most >= share)[0]]


def measure(picture):
    data = numpy.asarray(picture).astype(float); high, wide = data.shape[:2]
    light = data @ LIGHT
    # The page's own colour: the most common dark one down its left edge.
    edge = data[:, :max(4, wide // 200)].reshape(-1, 3).round().astype(int)
    colors, counts = numpy.unique(edge, axis=0, return_counts=True)
    page = colors[counts.argmax()]
    off = numpy.abs(data - page).sum(axis=2)
    top = off[:int(high * .3)]
    shown = numpy.where((top > 12).mean(axis=0) > .3)[0]
    picture_from = round(float(shown[0] / wide), 3) if len(shown) else None
    # Down the picture, right of the text: where it ends.
    right = (off[:, int(wide * .7):int(wide * .97)] > 12).mean(axis=1)
    bare = numpy.where(right < .02)[0]
    return {
        'page': tuple(int(v) for v in page), 'left edge in it': round(float(counts.max() / counts.sum()), 2),
        'picture from': picture_from, 'top right': tuple(int(v) for v in data[int(high * .03), int(wide * .985)]),
        'first bare row': round(float(bare[0] / high), 3) if len(bare) else None,
        'darker than the page': round(float((light < page @ LIGHT - 4).mean()), 3), 'black': round(float((data.max(axis=2) < 3).mean()), 3),
        'lines across': lines(light), 'lines down': lines(light.T),
    }


def moved(before, after):
    """How far the picture and the text beside it went up, in pixels."""
    before, after = (numpy.asarray(picture).astype(float) @ LIGHT for picture in (before, after)); high, wide = before.shape
    def went(left, right, top, bottom):
        a, b = before[:, int(wide * left):int(wide * right)], after[int(high * top):int(high * bottom), int(wide * left):int(wide * right)]
        start = int(high * top); room = high - start - len(b)
        errors = [float(numpy.abs(a[start + n:start + n + len(b)] - b).mean()) for n in range(room)]
        return int(numpy.argmin(errors)), round(min(errors), 1)
    return {'picture': went(.72, .96, 0, .2), 'text': went(.03, .3, .12, .5)}


def grid(picture, across=16, down=9):
    data = numpy.asarray(picture).astype(int); high, wide = data.shape[:2]
    return [' '.join('%02x%02x%02x' % tuple(data[int((y + .5) * high / down), int((x + .5) * wide / across)]) for x in range(across)) for y in range(down)]


if __name__ == '__main__':
    from PIL import Image
    for name in sys.argv[1:]: print(name.rsplit('/', 1)[-1], measure(Image.open(name).convert('RGB')))
