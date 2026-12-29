STEPS = [
    ('wait', 5), ('press', 'Add Server'), ('wait', 2), ('click', .4, .52), ('wait', 2),
    ('click', .5, .52), ('wait', 1), ('type', 'http://127.0.0.1:8096'), ('wait', 1), ('show', 'typed'),
    ('press', 'Connect your BK'), ('wait', 1), ('click', .5, .61), ('wait', 3), ('show', 'found'),
    ('press', 'Continue'), ('wait', 3), ('show', 'sign in'),
    ('press', 'Username'), ('wait', 1), ('type', 'Sam'), ('wait', 1), ('show', 'name typed'),
    ('press', 'Password'), ('wait', 1), ('type', 'made up'), ('wait', 1), ('show', 'password typed'),
    ('press', 'Sign In'), ('wait', 6), ('show', 'signed in'),
    ('wait', 4), ('key', 'enter'), ('wait', 3), ('show', 'enter'),
    ('key', 'enter'), ('wait', 3), ('show', 'enter 2'),
    ('key', 'enter'), ('wait', 5), ('show', 'enter 3'),
]
