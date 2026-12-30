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
    ('press', 'Sort'), ('wait', 2), ('move', .5, .4), ('wheel', 10), ('wait', 1), ('press', 'Title'), ('wait', 4), ('show', 'sorted by name'), ('move', .97, .5), ('wait', 2), ('show', 'the letters'), ('click', .97, .5), ('wait', 4), ('show', 'a letter picked'),
    ('press', 'Filter'), ('wait', 2), ('press', 'Genre'), ('wait', 2), ('show', 'the genres'), ('press', 'Action'), ('wait', 3), ('key', 'esc'), ('wait', 1), ('key', 'esc'), ('wait', 1), ('show', 'action films'),
]
# The Home tab of a page opened from Home.
HOME = [('click', .33, .07), ('wait', 4)]
COLLECTIONS = [*HOME, ('press', 'For You'), ('wait', 2), ('press', 'Collections'), ('wait', 6), ('show', 'collections'), ('click', .1, .48), ('wait', 6), ('show', 'a collection')]
SEARCH = [
    ('marks', .065), ('click', .08, .065), ('wait', 4), ('show', 'search'), ('type', 'glass'), ('wait', 4), ('show', 'glass typed'),
    ('click', .36, .45), ('wait', 6), ('show', 'the title found'),
]
# The controls go by themselves, so each of these moves the mouse first.
def over(x, y): return ('move', .5, .45), ('wait', .5), ('move', x, y), ('wait', .7)
def on(x, y): return *over(x, y), ('click', x, y)
FILM = [
    ('click', .12, .58), ('wait', 10), ('move', .5, .5), ('wait', 1), ('title',), ('show', 'a film playing'), ('marks', .91),
    ('move', .4, .4), ('click', .5, .4), ('wait', 2), ('watch', 2), ('type', ' '), ('wait', 2), ('watch', 2),
    *over(.6, .78), ('show', 'the mouse on the timeline'), *on(.6, .78), ('wait', 3), ('show', 'after a click there'),
    *on(.1, .78), ('wait', 3), ('show', 'after a click near the start'), ('key', 'left'), ('wait', 2), ('key', 'right'), ('wait', 2), ('key', 'down', 4), ('wait', .5), ('read', 0, .6, 1, 1),
    *on(.68, .91), ('wait', 1), ('show', 'the subtitles menu'), ('key', 'esc'), ('wait', 1), ('title',),
    *on(.56, .91), ('wait', 1), ('show', 'the audio menu'), ('click', .3, .3), ('wait', 1), ('watch', 1), ('title',),
    ('type', 'f'), ('wait', 3), ('title',), ('move', .4, .4), ('wait', 1), ('show', 'full screen by F'), ('type', 'f'), ('wait', 3), ('title',),
    ('double', .5, .4), ('wait', 3), ('title',), ('watch', 1), ('key', 'esc'), ('wait', 3), ('title',), ('watch', 1),
    *on(.88, .91), ('wait', 3), ('title',), ('key', 'f11'), ('wait', 3), ('title',), ('watch', 1),
    ('client', 1000, 640), ('wait', 3), *over(.5, .6), ('show', 'a small window'), *on(.68, .91), ('wait', 1), ('show', 'a menu in a small window'), ('key', 'esc'), ('wait', 1), ('client', 1278, 672), ('wait', 2),
    ('key', 'esc'), ('wait', 5), ('title',), ('show', 'back from the film'),
]
SETTINGS = [
    *HOME, ('show', 'Home again'), ('marks', .065), ('click', .945, .065), ('wait', 2), ('show', 'the avatar menu'), ('press', 'Settings'), ('wait', 4), ('show', 'settings'),
    ('press', 'Appearance'), ('wait', 2), ('press', 'Poster Size'), ('wait', 2), ('show', 'the size picker'), ('press', 'Extra Large'), ('wait', 2), ('show', 'a bigger size'),
    ('press', 'Playback'), ('wait', 2), ('move', .5, .6), ('wheel', -20), ('wait', 2), ('press', 'Advanced'), ('wait', 2), ('press', 'Player'), ('wait', 2), ('move', .5, .3), ('wait', 1), ('show', 'the player page'),
    ('press', 'Support & About'), ('wait', 2), ('move', .5, .6), ('wheel', -10), ('wait', 1), ('show', 'about'),
]
CHECK = [('press', 'Check for updates'), ('wait', 3)]
UPDATE = [
    ('older', '1.0.001'), ('wait', 10), ('client', 1278, 672), ('wait', 2), ('show', 'an older copy opens'), ('click', .4, .635), ('wait', 1),
    ('click', .945, .065), ('wait', 2), ('press', 'Settings'), ('wait', 4), ('press', 'Support & About'), ('wait', 2), ('move', .5, .6), ('wheel', -10), ('wait', 1), *CHECK, ('show', 'an update'),
    ('press', 'Update'), ('updated', '1.0.001'), ('wait', 12), ('show', 'after the update'),
]
# Home by the wheel, one notch at a time, in a window of each size.
def rows(name): return ('move', .5, .8), ('wheel', 20), ('wait', 2), ('show', f'Home in {name}'), *(step for n in range(1, 7) for step in (('wheel', -1), ('wait', 2), ('show', f'Home in {name}, {n} down'))), ('wheel', 1), ('wait', 2), ('read', 0, 0, 1, 1), ('wheel', 20), ('wait', 2)
ROWS = [
    ('client', 1278, 672), ('wait', 2), ('saved', 'merge_continue'), *rows('a laptop window'),
    ('client', 1000, 640), ('wait', 3), *rows('a small window'),
    ('key', 'f11'), ('wait', 3), ('title',), *rows('a full screen'), ('key', 'f11'), ('wait', 3), ('client', 1278, 672), ('wait', 2), ('reopen',), ('wait', 12), ('client', 1278, 672), ('wait', 2), ('show', 'Home opened again'), ('saved', 'merge_continue'),
]
PILLS = [
    ('marks', .065), ('lights', 'the crown', .045, .065), ('lights', 'the search icon', .085, .065), ('lights', 'the clock', .885, .065), ('lights', 'the avatar', .955, .065),
    ('click', .045, .065), ('wait', 4), ('show', 'a click on the crown'), ('lights', 'the back arrow', .04, .065), ('click', .04, .065), ('wait', 4), ('show', 'back by the arrow'),
    ('click', .885, .065), ('wait', 3), ('show', 'a click on the clock'), ('key', 'esc'), ('wait', 2),
]
SECTIONS = [
    ('click', .955, .065), ('wait', 3), ('press', 'Appearance'), ('wait', 2), ('press', 'Home Sections'), ('wait', 3), ('show', 'Home Sections'), ('lights', 'its back arrow', .128, .07), ('click', .128, .07), ('wait', 2), ('see', 'Theme Colors'),
    ('press', 'Poster Size'), ('wait', 2), ('show', 'a pick list'), ('marks', .2), ('marks', .15), ('key', 'esc'), ('wait', 2), ('press', 'Theme Colors'), ('wait', 3), ('show', 'Theme Colors'), ('key', 'esc'), ('wait', 2), ('key', 'esc'), ('wait', 2),
]
DELAYS = [
    ('lights', 'the cast arrow', .972, .75), ('marks', .78), ('click', .972, .75), ('wait', 2), ('show', 'the cast by its arrow'), ('marks', .78),
    ('click', .1, .58), ('wait', 10), *on(.56, .91), ('wait', 1), ('press', 'Audio Delay'), ('wait', 2), ('show', 'the audio delay'),
    *(step for text in ('100 ms', '10 ms') for step in (('beside', text, .045), ('wait', 1), ('beside', text, .045), ('wait', 1), ('read', .55, .2, 1, 1), ('beside', text, -.045), ('wait', 1), ('read', .55, .2, 1, 1))),
    ('key', 'right'), ('wait', 1), ('read', .55, .2, 1, 1), ('key', 'esc'), ('wait', 1), ('key', 'esc'), ('wait', 1), ('show', 'the film again'),
    *on(.68, .91), ('wait', 1), ('press', 'Subtitles'), ('wait', 2), ('show', 'the subtitles'), ('press', 'English'), ('wait', 3), ('show', 'one picked'), ('press', 'Delay'), ('wait', 2), ('show', 'the subtitle delay'), ('beside', '100 ms', .045), ('wait', 1), ('read', .55, .2, 1, 1),
    ('client', 1000, 640), ('wait', 2), ('show', 'it in a small window'), ('client', 1278, 672), ('key', 'esc'), ('wait', 1), ('key', 'esc'), ('wait', 1), ('key', 'esc'), ('wait', 4), ('show', 'the title again'),
]
CALENDAR = [
    ('calendar',), ('wait', 12), ('client', 1278, 672), ('wait', 2), ('press', 'For You'), ('wait', 2), ('press', 'Calenda'), ('wait', 5), ('show', 'the calendar'), ('marks', .3),
    ('lights', 'a day', .2, .23), ('lights', 'a show', .2, .6), ('lights', 'the next week', .72, .23),
    ('move', .4, .7), ('wheel', -3), ('wait', 2), ('show', 'the calendar by the wheel'), ('click', .97, .6), ('wait', 2), ('show', 'its row by the arrow'), ('click', .4, .23), ('wait', 2), ('show', 'a day picked'), ('click', .2, .6), ('wait', 5), ('show', 'a show opened from it'), ('click', .04, .065), ('wait', 3), ('show', 'back on the calendar'),
]
KIDS = [
    ('kids', True), ('wait', 12), ('client', 1278, 672), ('wait', 3), ('show', 'Kids Home'), ('lights', 'the card', .3, .5), ('lights', 'a new movie', .72, .45), ('lights', 'a face', .1, .85), ('move', .5, .6), ('wheel', -5), ('wait', 2), ('show', 'Kids Home by the wheel'), ('wheel', 5), ('wait', 1),
    ('click', .72, .17), ('wait', 4), ('show', 'My Shows'), ('lights', 'a show', .1, .45), ('lights', 'the back arrow', .04, .065), ('press', 'Spell it'), ('wait', 2), ('show', 'the letters'), ('lights', 'a letter', .1, .5), ('press', 'Spell it'), ('wait', 2),
    ('click', .1, .45), ('wait', 5), ('show', 'a kids title'), ('lights', 'its play card', .3, .45), ('lights', 'an episode', .2, .85), ('kids', False), ('wait', 10),
]
STEPS = [*SIGN_IN, ('client', 1278, 672), ('wait', 2), *PILLS, *SECTIONS, *SEARCH, *DELAYS, *CALENDAR, *KIDS]
