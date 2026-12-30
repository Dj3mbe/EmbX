SIGN_IN = [
    ('wait', 5), ('key', 'enter'), ('wait', 2), ('key', 'enter'), ('wait', 2),
    ('click', .5, .52), ('wait', 1), ('type', 'http://127.0.0.1:8096'), ('wait', 1),
    ('key', 'enter'), ('wait', 3), ('see', 'Server found'),
    ('key', 'enter'), ('wait', 4), ('see', "Who's watching"),
    ('key', 'enter'), ('wait', 3), ('click', .5, .46), ('wait', 1), ('type', 'made up'), ('wait', 1),
    ('key', 'enter'), ('wait', 10), ('show', 'after signing in'),
]
LIBRARY = [
    ('client', 1278, 672), ('press', 'Movies'), ('wait', 2), ('show', 'the Movies list'), ('press', 'Movies (Remux)'), ('wait', 6), ('show', 'a library'),
    ('press', 'Browse'), ('wait', 5), ('show', 'its Browse page'),
    ('press', 'Sort'), ('wait', 2), ('show', 'the sort panel'), ('key', 'esc'), ('wait', 1),
    ('press', 'Filter'), ('wait', 2), ('show', 'the filter panel'), ('key', 'esc'), ('wait', 1),
    ('move', .5, .7), ('wheel', -10), ('wait', 2), ('show', 'further down'),
    ('move', .978, .6), ('wait', 2), ('show', 'the letters'),
]
COLLECTIONS = [('press', 'Collections'), ('wait', 6), ('show', 'collections'), ('click', .15, .6), ('wait', 6), ('show', 'a collection')]
SEARCH = [
    ('press', 'Search'), ('wait', 4), ('show', 'search'), ('type', 'glass'), ('wait', 4), ('show', 'glass typed'),
    ('click', .12, .6), ('wait', 6), ('show', 'the title found'),
]
FILM = [
    ('press', 'Play'), ('wait', 12), ('move', .5, .5), ('wait', 1), ('title',), ('show', 'a film playing'),
    ('click', .5, .4), ('wait', 3), ('show', 'paused by a click'), ('type', ' '), ('wait', 3),
    ('move', .5, .5), ('wait', 1), ('move', .6, .83), ('wait', 2), ('show', 'the mouse on the timeline'), ('click', .6, .83), ('wait', 5), ('show', 'after a click there'),
    ('key', 'left'), ('wait', 2), ('key', 'right'), ('wait', 2), ('key', 'down', 4), ('wait', 1), ('show', 'the volume down by keys'),
    ('press', 'Subtitles'), ('wait', 2), ('show', 'the subtitles menu'), ('key', 'esc'), ('wait', 1),
    ('move', .5, .5), ('wait', 1), ('press', 'Audio'), ('wait', 2), ('show', 'the audio menu'), ('key', 'esc'), ('wait', 1),
    ('type', 'f'), ('wait', 3), ('title',), ('show', 'full screen by F'), ('type', 'f'), ('wait', 3), ('title',),
    ('double', .5, .4), ('wait', 3), ('title',), ('key', 'esc'), ('wait', 3), ('title',),
    ('client', 1000, 640), ('wait', 3), ('move', .5, .5), ('wait', 1), ('show', 'a small window'), ('client', 1278, 672), ('wait', 2),
    ('key', 'esc'), ('wait', 5), ('title',), ('show', 'back from the film'),
]
SETTINGS = [
    ('key', 'esc', 3), ('wait', 3), ('show', 'Home again'), ('click', .965, .065), ('wait', 2), ('show', 'the avatar menu'), ('press', 'Settings'), ('wait', 4), ('show', 'settings'),
    ('press', 'Appearance'), ('wait', 2), ('press', 'Poster Size'), ('wait', 2), ('show', 'the size picker'), ('press', 'Large'), ('wait', 2), ('show', 'a bigger size'),
    ('press', 'Playback'), ('wait', 2), ('move', .5, .6), ('wheel', -20), ('wait', 2), ('press', 'Advanced'), ('wait', 2), ('press', 'Player'), ('wait', 2), ('move', .5, .3), ('wait', 1), ('show', 'the player page'),
    ('press', 'Support & About'), ('wait', 2), ('move', .5, .6), ('wheel', -10), ('wait', 1), ('show', 'about'), ('press', 'Check for updates'), ('wait', 4), ('show', 'an update check'),
]
UPDATE = [('older', '1.0.001'), ('wait', 12), ('show', 'an older copy opens'), ('press', 'Update'), ('updated', '1.0.001'), ('wait', 12), ('show', 'after the update')]
STEPS = [*SIGN_IN, *LIBRARY, *COLLECTIONS, *SEARCH, *FILM, *SETTINGS, *UPDATE]
