SIGN_IN = [
    ('wait', 5), ('key', 'enter'), ('wait', 2), ('key', 'enter'), ('wait', 2),
    ('click', .5, .52), ('wait', 1), ('type', 'http://127.0.0.1:8096'), ('wait', 1),
    ('key', 'enter'), ('wait', 3), ('see', 'Server found'),
    ('key', 'enter'), ('wait', 4), ('see', "Who's watching"),
    ('key', 'enter'), ('wait', 3), ('click', .5, .46), ('wait', 1), ('type', 'made up'), ('wait', 1),
    ('key', 'enter'), ('wait', 10), ('show', 'after signing in'),
]
LIBRARY = [
    ('client', 1278, 672), ('press', 'Movies'), ('wait', 2), ('press', 'Every Movie There Is'), ('wait', 6), ('show', 'a library'),
    ('press', 'Browse'), ('wait', 5),
    ('press', 'Sort'), ('wait', 2), ('move', .5, .4), ('wheel', 10), ('wait', 1), ('press', 'Title'), ('wait', 4), ('show', 'sorted by name'), ('key', 'esc'), ('wait', 1),
    ('press', 'Filter'), ('wait', 2), ('press', 'Genre'), ('wait', 2), ('show', 'the genres'), ('press', 'Action'), ('wait', 3), ('key', 'esc'), ('wait', 1), ('key', 'esc'), ('wait', 1), ('show', 'action films'),
    ('move', .975, .6), ('wait', 2), ('show', 'the letters'), ('click', .975, .6), ('wait', 4), ('show', 'a letter picked'),
]
# The Home tab of a page opened from Home.
HOME = [('click', .33, .07), ('wait', 4)]
COLLECTIONS = [*HOME, ('press', 'For You'), ('wait', 2), ('press', 'Collections'), ('wait', 6), ('show', 'collections'), ('click', .1, .48), ('wait', 6), ('show', 'a collection')]
SEARCH = [
    *HOME, ('marks', .065), ('click', .1, .065), ('wait', 4), ('show', 'search'), ('type', 'glass'), ('wait', 4), ('show', 'glass typed'),
    ('marks', .5), ('click', .12, .5), ('wait', 6), ('show', 'the title found'),
]
# The controls go by themselves, so each of these moves the mouse first.
def over(x, y): return ('move', .5, .45), ('wait', .5), ('move', x, y), ('wait', .7)
def on(x, y): return *over(x, y), ('click', x, y)
FILM = [
    ('press', 'Play'), ('wait', 8), ('move', .5, .5), ('wait', 1), ('title',), ('show', 'a film playing'), ('marks', .91),
    ('move', .4, .4), ('click', .5, .4), ('wait', 2), ('watch', 2), ('type', ' '), ('wait', 2), ('watch', 2),
    *over(.6, .78), ('show', 'the mouse on the timeline'), *on(.6, .78), ('wait', 3), ('show', 'after a click there'),
    *on(.1, .78), ('wait', 3), ('show', 'after a click near the start'), ('key', 'left'), ('wait', 2), ('key', 'right'), ('wait', 2), ('key', 'down', 4), ('wait', .5), ('read', 0, .6, 1, 1),
    *on(.68, .91), ('wait', 1), ('show', 'the subtitles menu'), ('key', 'esc'), ('wait', 1), ('title',),
    *on(.56, .91), ('wait', 1), ('show', 'the audio menu'), ('click', .3, .3), ('wait', 1), ('watch', 1), ('title',),
    ('type', 'f'), ('wait', 3), ('title',), ('move', .4, .4), ('wait', 1), ('show', 'full screen by F'), ('type', 'f'), ('wait', 3), ('title',),
    ('double', .5, .4), ('wait', 3), ('title',), ('watch', 1), ('key', 'esc'), ('wait', 3), ('title',),
    *on(.88, .91), ('wait', 3), ('title',), ('key', 'f11'), ('wait', 3), ('title',),
    ('client', 1000, 640), ('wait', 3), ('move', .5, .5), ('wait', 1), ('show', 'a small window'), ('client', 1278, 672), ('wait', 2),
    ('key', 'esc'), ('wait', 5), ('title',), ('show', 'back from the film'),
]
SETTINGS = [
    *HOME, ('show', 'Home again'), ('marks', .065), ('click', .945, .065), ('wait', 2), ('show', 'the avatar menu'), ('press', 'Settings'), ('wait', 4), ('show', 'settings'),
    ('press', 'Appearance'), ('wait', 2), ('press', 'Poster Size'), ('wait', 2), ('show', 'the size picker'), ('press', 'Extra Large'), ('wait', 2), ('show', 'a bigger size'),
    ('press', 'Playback'), ('wait', 2), ('move', .5, .6), ('wheel', -20), ('wait', 2), ('press', 'Advanced'), ('wait', 2), ('press', 'Player'), ('wait', 2), ('move', .5, .3), ('wait', 1), ('show', 'the player page'),
    ('press', 'Support & About'), ('wait', 2), ('move', .5, .6), ('wheel', -10), ('wait', 1), ('show', 'about'),
]
CHECK = [('press', 'Check for updates'), ('wait', 4), ('show', 'an update check')]
UPDATE = [
    ('older', '1.0.001'), ('wait', 4), ('client', 1278, 672), ('wait', 24),
    ('click', .945, .065), ('wait', 2), ('press', 'Settings'), ('wait', 4), ('press', 'Support & About'), ('wait', 2), ('move', .5, .6), ('wheel', -10), ('wait', 1), *CHECK,
    ('press', 'Update'), ('wait', 1), ('show', 'updating'), ('updated', '1.0.001'), ('wait', 12), ('show', 'after the update'),
]
STEPS = [*SIGN_IN, ('client', 1278, 672), ('wait', 2), *SEARCH, *FILM, *SETTINGS, *CHECK, *UPDATE]
