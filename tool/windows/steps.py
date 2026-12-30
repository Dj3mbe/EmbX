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
    ('key', 'down'), ('wait', 1), ('press', 'Playback'), ('wait', 2), ('press', 'Stats'), ('wait', 2),
    ('key', 'down', 25), ('wait', 1), ('press', 'Show mpv Statistics'), ('wait', 8), ('show', 'statistics'),
    ('key', 'esc'), ('wait', 2), ('show', 'back once'),
    ('key', 'esc'), ('wait', 3), ('show', 'back twice'),
    ('press', 'Resume'), ('wait', 1), ('key', 'esc', 2), ('wait', 5), ('show', 'left before the picture'),
    # The same with the picture drawn inside the app's window.
    ('set', 'video_renderer', 'inApp'), ('wait', 8), *PLAY,
    ('key', 'down'), ('wait', 1), ('press', 'Playback'), ('wait', 2), ('press', 'Stats'), ('wait', 2),
    ('key', 'down', 25), ('wait', 1), ('press', 'Show mpv Statistics'), ('wait', 8), ('show', 'statistics'),
]
