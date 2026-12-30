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
    ('client', 1150, 672), ('move', .5, .02), ('wait', 4), ('show', 'home'), ('specks',),
    ('click', .15, .62), ('wait', 6), ('show', 'the first title'), ('specks',),
    ('key', 'esc'), ('wait', 3), ('wheel', -10), ('wait', 2), ('show', 'further down'), ('specks',),
    ('click', .15, .75), ('wait', 6), ('show', 'another title'), ('specks',),
    ('client', 1150, 640), ('wait', 3), ('show', 'the same, shorter'),
]
