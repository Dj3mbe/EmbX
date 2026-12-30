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
TOP = [('wheel', 60), ('wait', 3)]
STEPS = [
    *SIGN_IN, ('bar',),
    ('client', 1278, 672), ('move', .5, .3), ('wait', 5), ('show', 'home on a small laptop'), ACROSS, ('specks',),
    ('click', .972, .65), ('wait', 2), ('show', 'after a row arrow'),
    ('move', .5, .65), ('shift wheel', 5), ('wait', 2), ('show', 'back by shift and wheel'),
    ('move', .5, .7), ('wait', 2), ('show', 'pointing at a card'),
    ('press', 'Movies'), ('wait', 2), ('show', 'the list of movie libraries'),
    ('press', 'TV Shows'), ('wait', 2), ('show', 'the list of show libraries'),
    ('press', 'More'), ('wait', 2), ('show', 'the list under More'),
    ('click', .7, .35), ('wait', 2), ('show', 'lists closed'),
    ('wheel', -4), ('wait', 2), ('show', 'further down'), ('wheel', -4), ('wait', 2), ('show', 'and further'), ('wheel', -40), ('wait', 2), ('show', 'the end'), *TOP,
    ('client', 1880, 980), ('wait', 5), ('show', 'home, wide'),
    ('client', 1000, 700), ('wait', 5), ('show', 'home, narrow'),
    ('client', 1278, 672), ('wait', 4),
    ('click', .15, .68), ('wait', 6), ('show', 'a show'), ('specks',),
    ('move', .3, .6), ('wait', 2), ('show', 'pointing at a round button'),
    ('move', .5, .8), ('wheel', -8), ('wait', 2), ('show', 'down the page'), ('click', .972, .5), ('wait', 2), ('show', 'after its row arrow'),
    ('click', .053, .07), ('wait', 4), ('show', 'home again by the back button'),
    ('wheel', -5), ('wait', 2), ('show', 'rows to pick a film from'), ('click', .15, .75), ('wait', 6), ('show', 'a film'), ('client', 1880, 980), ('wait', 4), ('show', 'the film, wide'),
    ('key', 'esc'), ('wait', 3), ('show', 'home again by Esc'),
    # A copy set up before it took the default Home.
    ('forget', 'home_sections_config', 'embx_default_', 'embx_phone_tv'), ('wait', 12), ('show', 'the older copy after an update'),
]
