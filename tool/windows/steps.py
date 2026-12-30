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
    ('client', 1278, 672), ('move', .5, .7), ('wait', 5),
    ('wheel', -7), ('wait', 3), ('show', 'rows to pick a film from'), ('click', .15, .75), ('wait', 6), ('show', 'a film'), ACROSS,
    *[step for x in range(20, 46, 3) for step in (('move', x / 100, .62), ('wait', 1), ('read', .1, .55, .6, .75))],
    ('move', .5, .85), ('click', .972, .83), ('wait', 2), ('show', 'after the cast arrow'),
    ('click', .053, .07), ('wait', 4), ('show', 'the same rows again by the back button'),
    ('move', .5, .7), ('wheel', 60), ('wait', 2), ('move', .15, .68), ('wait', 1), ('click', .15, .68), ('wait', 6),
    *[step for x in range(20, 46, 3) for step in (('move', x / 100, .59), ('wait', 1), ('read', .1, .52, .6, .72))],
    ('click', .1, .59), ('wait', 12), ('move', .5, .5), ('wait', 1), ('show', 'a film playing'), ('client', 1600, 900), ('wait', 3), ('show', 'the film, resized'),
    ('key', 'esc'), ('wait', 2), ('key', 'esc'), ('wait', 5), ('show', 'back from the film'),
    ('key', 'esc'), ('wait', 3), ('client', 800, 500), ('wait', 4), ('show', 'the smallest window'), ('client', 1278, 672), ('wait', 3),
    # A copy set up before it took the default Home.
    ('forget', 'home_sections_config', 'embx_default_', 'embx_phone_tv', 'pref_merge_continue', 'pref_home_rows'), ('wait', 12), ('show', 'the older copy after an update'),
    ('move', .5, .7), ('wheel', -8), ('wait', 3), ('show', 'its rows further down'),
]
