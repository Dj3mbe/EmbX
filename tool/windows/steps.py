PLAY = [
    ('press', 'Fog Signal'), ('wait', 5), ('press', 'Resume'), ('watch', 20), ('show', 'film'), ('wait', 6),
    ('key', 'space'), ('watch', 5), ('key', 'space'), ('watch', 15), ('show', 'gone on'), ('wait', 6),
]

STEPS = [
    # Sign in with the keyboard alone, mistakes and all.
    ('wait', 5), ('key', 'enter'), ('wait', 2), ('key', 'enter'), ('wait', 2), ('show', 'address'),
    ('click', .5, .52), ('wait', 1), ('type', 'http://127.0.0.1:8099'), ('key', 'back'), ('type', '6'), ('wait', 1), ('show', 'address typed'),
    ('key', 'enter'), ('wait', 3), ('see', 'Server found'),
    ('key', 'enter'), ('wait', 4), ('see', "Who's watching"),
    ('key', 'enter'), ('wait', 3), ('click', .5, .46), ('wait', 1), ('type', 'made upp'), ('key', 'back'), ('wait', 1), ('show', 'password typed'),
    ('key', 'enter'), ('wait', 7), ('see', 'Your setup'),
    ('press', 'Skip setup'), ('wait', 8), ('see', 'Continue Watching'),
    # Play a film. The picture has a window of its own behind the app's.
    *PLAY,
    ('size', 900, 600), ('watch', 3), ('show', 'smaller window'),
    ('place', 300, 150), ('watch', 2), ('minimize',), ('wait', 2), ('restore',), ('watch', 3), ('show', 'back from the taskbar'),
    ('size', 1500, 900), ('watch', 4), ('show', 'bigger window'),
    # Faster than reading the window: the controls fade on their own.
    ('move', .5, .5), ('key', 'down'), ('wait', .5), ('click', .84, .91), ('wait', 2), ('click', .67, .8), ('wait', 2),
    ('move', .5, .7), *[('wheel', -5)] * 6, ('wait', 1), ('press', 'Show mpv Statistics'), ('wait', 6), ('show', 'statistics'),
    ('key', 'esc'), ('wait', 3), ('show', 'left the film'),
    ('press', 'Resume'), ('wait', .5), ('key', 'esc'), ('wait', 6), ('show', 'left before the picture'),
    # Closed in the middle of a film, it still knows who is watching.
    ('press', 'Resume'), ('wait', 8), ('reopen',), ('wait', 10), ('show', 'opened again'),
]
