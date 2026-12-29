STEPS = [
    ('wait', 5), ('press', 'Add Server'), ('wait', 2), ('click', .4, .52), ('wait', 2),
    ('click', .5, .52), ('wait', 1), ('type', 'http://127.0.0.1:8096'), ('wait', 1), ('show', 'typed'),
    ('press', 'Connect your BK'), ('wait', 1), ('click', .5, .61), ('wait', 3), ('show', 'found'),
    ('key', 'enter'), ('wait', 4), ('show', 'who'),
    ('key', 'enter'), ('wait', 3), ('show', 'sign in'),
    ('key', 'enter'), ('wait', 1), ('type', 'made-up'), ('wait', 1), ('show', 'password typed'),
    ('click', .54, .52), ('wait', 5), ('show', 'signed in'),
    ('wait', 8), ('show', 'later'), ('key', 'enter'), ('wait', 3), ('show', 'enter'),
    ('key', 'enter'), ('wait', 3), ('show', 'enter 2'),
    ('key', 'enter'), ('wait', 6), ('show', 'enter 3'),
    ('key', 'enter'), ('wait', 6), ('show', 'enter 4'),
]
