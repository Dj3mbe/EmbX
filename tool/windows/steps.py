STEPS = [
    # Sign in with the keyboard alone, mistakes and all.
    ('wait', 5), ('key', 'enter'), ('wait', 2), ('key', 'enter'), ('wait', 2), ('show', 'address'),
    ('click', .5, .52), ('wait', 1), ('type', 'http://127.0.0.1:8099'), ('key', 'back'), ('type', '6'), ('wait', 1), ('show', 'address typed'),
    ('key', 'enter'), ('wait', 3), ('see', 'Server found'),
    ('key', 'enter'), ('wait', 4), ('see', "Who's watching"),
    ('key', 'enter'), ('wait', 3), ('click', .5, .46), ('wait', 1), ('type', 'made upp'), ('key', 'back'), ('wait', 1), ('show', 'password typed'),
    ('key', 'enter'), ('wait', 7), ('see', 'Your setup'),
    ('press', 'Skip setup'), ('wait', 8), ('see', 'Continue Watching'),
    # Play a film with the mouse, then leave it.
    ('press', 'Fog Signal'), ('wait', 5), ('show', 'title page'),
    ('press', 'Resume'), ('wait', 10), ('show', 'film'),
    ('wait', 4), ('show', 'film later'),
    ('key', 'space'), ('wait', 2), ('show', 'paused'),
    ('key', 'esc'), ('wait', 4), ('show', 'left the film'),
    # Closed and opened again, it still knows who is watching.
    ('reopen',), ('wait', 10), ('show', 'opened again'),
    ('size', 900, 600), ('wait', 2), ('show', 'smaller window'),
    ('size', 1500, 950), ('wait', 2), ('show', 'bigger window'),
]
