STEPS = [
    ('wait', 5), ('press', 'Add Server'), ('wait', 2), ('press', 'Client Area'), ('wait', 2), ('show', 'address'),
    ('click', .5, .52), ('wait', 1), ('type', 'http://127.0.0.1:8096'), ('wait', 1), ('show', 'typed'),
    ('key', 'back', 2), ('wait', 1), ('show', 'after two backspaces'), ('type', '96'), ('wait', 1), ('show', 'typed again'),
    ('press', 'Connect'), ('wait', 3), ('show', 'found'),
    ('press', 'Continue'), ('wait', 3), ('show', 'sign in'),
]
