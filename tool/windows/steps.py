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
