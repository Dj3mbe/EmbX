STEPS = [
    # Sign in with the keyboard alone, mistakes and all.
    ('wait', 5), ('key', 'enter'), ('wait', 2), ('key', 'enter'), ('wait', 2), ('show', 'address'),
    ('click', .5, .52), ('wait', 1), ('type', 'http://127.0.0.1:8099'), ('key', 'back'), ('type', '6'), ('wait', 1), ('show', 'address typed'),
    ('key', 'enter'), ('wait', 3), ('see', 'Server found'),
    ('key', 'enter'), ('wait', 4), ('see', "Who's watching"),
    ('key', 'enter'), ('wait', 3), ('click', .5, .46), ('wait', 1), ('type', 'made upp'), ('key', 'back'), ('wait', 1), ('show', 'password typed'),
    ('key', 'enter'), ('wait', 7), ('see', 'Your setup'),
    ('press', 'Skip setup'), ('wait', 8), ('see', 'Continue Watching'),
    # Play a film with the mouse. The picture has a window of its own behind the app's.
    ('press', 'Fog Signal'), ('wait', 5), ('show', 'title page'),
    ('press', 'Resume'), ('wait', 10), ('show', 'film'),
    ('wait', 8), ('show', 'film without controls'),
    ('key', 'down'), ('wait', 1), ('show', 'controls over the film'),
    ('size', 900, 600), ('wait', 2), ('show', 'film, smaller window'),
    ('place', 300, 150), ('wait', 1), ('show', 'film, moved window'),
    ('minimize',), ('wait', 2), ('restore',), ('wait', 2), ('show', 'film, back from the taskbar'),
    ('size', 1500, 900), ('wait', 2), ('show', 'film, bigger window'),
    ('key', 'space'), ('wait', 2), ('show', 'paused'), ('key', 'space'), ('wait', 1),
    ('key', 'down'), ('wait', 1), ('press', 'Playback'), ('wait', 2), ('show', 'playback menu'),
    ('press', 'Stats'), ('wait', 2), ('press', 'Show mpv Statistics'), ('wait', 3), ('show', 'statistics'),
    ('key', 'esc'), ('wait', 2), ('show', 'back once'),
    ('key', 'esc'), ('wait', 2), ('show', 'back twice'),
    ('key', 'esc'), ('wait', 3), ('show', 'back three times'),
    # Closed in the middle of a film.
    ('press', 'Resume'), ('wait', 10), ('show', 'film again'),
    # It still knows who is watching.
    ('reopen',), ('wait', 10), ('show', 'opened again'),
]
