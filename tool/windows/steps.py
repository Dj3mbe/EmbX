SIGN_IN = [
    ('wait', 5), ('key', 'enter'), ('wait', 2), ('key', 'enter'), ('wait', 2),
    ('click', .5, .52), ('wait', 1), ('type', 'http://127.0.0.1:8096'), ('wait', 1),
    ('key', 'enter'), ('wait', 3), ('see', 'Server found'),
    ('key', 'enter'), ('wait', 4), ('see', "Who's watching"),
    ('key', 'enter'), ('wait', 3), ('click', .5, .46), ('wait', 1), ('type', 'made up'), ('wait', 1),
    ('key', 'enter'), ('wait', 10), ('show', 'after signing in'),
]
# Along two lines from left to right, to see where the backdrop starts.
ACROSS = ('colors', *[(x / 100, y) for y in (.3, .6) for x in (5, 15, 25, 29, 31, 32, 34, 37, 40, 45, 50, 60, 70, 80, 90)])
STEPS = [
    *SIGN_IN,
    ('size', 1920, 1040), ('move', .5, .02), ('wait', 4), ('show', 'home, wide'), ACROSS,
    ('wheel', -5), ('wait', 2), ('show', 'wheel down'), ('wheel', -10), ('wait', 2), ('show', 'wheel further down'), ('wheel', -30), ('wait', 2), ('show', 'the end'),
    ('move', .4, .6), ('wait', 3), ('show', 'pointing at a card'),
]
