import os
SIGN_IN = [
    ('wait', 5), ('key', 'enter'), ('wait', 2), ('key', 'enter'), ('wait', 2),
    ('click', .5, .52), ('wait', 1), ('type', 'http://127.0.0.1:8096'), ('wait', 1),
    ('key', 'enter'), ('wait', 3), ('see', 'Server found'),
    ('key', 'enter'), ('wait', 4), ('see', "Who's watching"),
    ('key', 'enter'), ('wait', 3), ('click', .5, .46), ('wait', 1), ('type', 'made up'), ('wait', 1),
    ('key', 'enter'), ('wait', 10), ('show', 'after signing in'),
]
PLAIN = [('client', 1278, 672), ('wait', 2)]
LIBRARY = [
    ('client', 1278, 672), ('press', 'Movies'), ('wait', 2), ('press', 'Every Movie There Is'), ('wait', 6), ('show', 'a library'),
    ('press', 'Browse'), ('wait', 5),
    ('press', 'Sort'), ('wait', 2), ('move', .5, .4), ('wheel', 10), ('wait', 1), ('press', 'Title'), ('wait', 4), ('show', 'sorted by name'), ('move', .97, .5), ('wait', 2), ('show', 'the letters'), ('click', .97, .5), ('wait', 4), ('show', 'a letter picked'),
    ('press', 'Filter'), ('wait', 2), ('press', 'Genre'), ('wait', 2), ('show', 'the genres'), ('press', 'Action'), ('wait', 3), ('key', 'esc'), ('wait', 1), ('key', 'esc'), ('wait', 1), ('show', 'action films'),
]
HOME = [('home',), ('wait', 4)]
COLLECTIONS = [*HOME, ('press', 'For You'), ('wait', 2), ('press', 'Collections'), ('wait', 6), ('show', 'collections'), ('click', .1, .48), ('wait', 6), ('show', 'a collection')]
SEARCH = [
    *HOME, ('show', 'Home'), ('click', .08, .065), ('wait', 4), ('show', 'search'), ('lights', 'the mic', .738, .165),
    ('type', 'glass'), ('wait', 4), ('show', 'glass typed'), ('lights', 'the cross', .705, .165), ('click', .705, .165), ('wait', 3), ('show', 'after the cross'),
    ('type', 'ember'), ('key', 'enter'), ('wait', 4), ('show', 'ember and Enter'), ('key', 'down'), ('wait', 1), ('key', 'enter'), ('wait', 6), ('show', 'its page by keys'),
    ('key', 'esc'), ('wait', 4), ('show', 'back in the results'), ('key', 'esc'), ('wait', 2), ('show', 'the first Esc'),
    ('type', 'x'), ('wait', 2), ('click', .705, .165), ('wait', 2), ('type', 'moons'), ('wait', 4), ('click', .08, .6), ('wait', 6), ('show', 'a page by mouse'), ('click', .04, .052), ('wait', 4), ('show', 'back by its arrow'),
    ('press', 'ember'), ('wait', 4), ('show', 'a recent search picked'), ('press', 'Movies 1'), ('wait', 2), ('show', 'its Movies tab'),
    ('click', .705, .165), ('wait', 2), ('type', 'a'), ('wait', 5), ('show', 'many results'), ('move', .5, .7), ('wheel', -5), ('wait', 2), ('show', 'after the wheel'), ('wheel', 20), ('wait', 1),
    ('client', 1000, 640), ('wait', 3), ('show', 'a small window'), ('client', 800, 560), ('wait', 3), ('show', 'a smaller window'), *PLAIN,
    ('click', .738, .165), ('wait', 3), ('show', 'the mic'), ('wait', 9), ('show', 'the mic, later'), ('click', .5, .165), ('wait', 1), ('press', 'Clear All'), ('wait', 2), ('show', 'no recent searches'),
    ('key', 'esc'), ('wait', 3), ('show', 'after the last Esc'),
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
    ('press', 'Poster Size'), ('wait', 2), ('show', 'a pick list'), ('marks', .2), ('marks', .15), ('key', 'esc'), ('wait', 2), ('press', 'Theme Colors'), ('wait', 3), ('show', 'Theme Colors'), ('reopen',), ('wait', 12), ('client', 1278, 672), ('wait', 2),
]
CAST = [
    ('marks', .78), ('marks', .89), ('click', .972, .79), ('wait', 2), ('show', 'the cast by its arrow'), ('marks', .78), ('marks', .89), ('click', .039, .79), ('wait', 2), ('marks', .78), ('marks', .89), ('see', 'Glass'),
]
def louder(text): return ('beside', text, .045), ('wait', 1), ('beside', text, .045), ('wait', 1), ('beside', text, -.045), ('wait', 1)
DELAYS = [
    ('click', .1, .58), ('wait', 10), *on(.56, .91), ('wait', 1), ('press', 'Audio Delay'), ('wait', 2), *louder('100'), ('show', 'the audio delay after two up and one down'),
    ('key', 'esc'), ('wait', 1), ('title',),
    *on(.68, .91), ('wait', 1), ('press', 'Off'), ('wait', 2), ('press', 'English'), ('wait', 3), ('move', .5, .4), ('wait', 1), *on(.68, .91), ('wait', 1), ('show', 'the subtitles on'), ('press', 'Delay'), ('wait', 2), *louder('100'), ('show', 'the subtitle delay after two up and one down'),
    ('client', 1000, 640), ('wait', 2), ('show', 'it in a small window'), ('client', 1278, 672), ('wait', 2), ('reopen',), ('wait', 12), ('client', 1278, 672), ('wait', 3),
]
CALENDAR = [
    ('calendar',), ('wait', 12), ('client', 1278, 672), ('wait', 2), ('press', 'For You'), ('wait', 2), ('press', 'Calenda'), ('wait', 5), ('show', 'the calendar'), ('marks', .3),
    ('lights', 'a day', .2, .23), ('lights', 'a show', .2, .6), ('lights', 'the next week', .72, .23),
    ('move', .4, .7), ('wheel', -3), ('wait', 2), ('show', 'the calendar by the wheel'), ('click', .97, .6), ('wait', 2), ('show', 'its row by the arrow'), ('click', .4, .23), ('wait', 2), ('show', 'a day picked'), ('click', .2, .6), ('wait', 5), ('show', 'a show opened from it'), ('click', .04, .065), ('wait', 3), ('show', 'back on the calendar'),
]
KIDS = [
    ('kids', True), ('wait', 12), ('client', 1278, 672), ('wait', 3), ('click', .72, .17), ('wait', 4), ('click', .1, .45), ('wait', 6), ('show', 'a kids title'), ('lights', 'its play card', .3, .45), ('lights', 'an episode', .2, .85), ('client', 1000, 640), ('wait', 3), ('show', 'it in a small window'), ('move', .5, .6), ('wheel', -5), ('wait', 2), ('show', 'its end by the wheel'), ('kids', False), ('wait', 12),
]
# The card on opening, with a server that answers at once and one that doesn't.
CARD = [
    *(step for slow in (False, True) for step in (('slow', slow), ('older', '1.0.001'), ('when', 'Update available', 25), *PLAIN, ('show', 'an older copy opened, slow server ' + str(slow)))), ('slow', False),
    ('press', 'Update'), ('updated', '1.0.001'), ('wait', 12), *PLAIN, ('show', 'after the update'),
]
def title(name): return *HOME, ('click', .08, .065), ('wait', 4), ('type', name), ('wait', 4), ('click', .08, .6), ('wait', 7), ('show', f'the page of {name}')
# Which copy plays is in the server's own lines, printed at the end.
def plays(name): return ('click', .1, .58), ('wait', 9), ('title',), ('show', f'{name} playing'), ('key', 'esc'), ('wait', 5)
COPIES = [
    *title('glass'), *plays('Auto'), ('click', .174, .58), ('wait', 2), ('show', 'the versions'), ('click', .5, .53), ('wait', 4), ('show', 'the page with 4K picked'), *plays('the picked 4K'),
    *title('copper'), *plays('a film in 4K alone'), *title('nightferry'), *plays('an episode'),
]
MENU = [
    *title('glass'), ('lights', 'the back arrow', .04, .065), ('click', .1, .58), ('wait', 9), ('type', ' '), ('wait', 1), ('move', .5, .45), ('lights', "the player's back arrow", .035, .057),
    *on(.8, .91), ('wait', 1), ('show', 'the playback menu'), *(('steady', .8, y, z) for y, z in ((.4, .46), (.46, .52), (.52, .63), (.63, .69), (.69, .74))), ('key', 'esc'), ('wait', 1), ('key', 'esc'), ('wait', 5),
]
PAGE = [
    ('move', .5, .3), *(step for n in range(1, 6) for step in (('wheel', -1), ('wait', 1), ('show', f'the page {n} down'))), ('wheel', 20), ('wait', 1),
    ('click', .972, .79), ('wait', 2), ('show', 'the cast by its arrow'), ('marks', .78), ('marks', .82), ('click', .34, .79), ('wait', 6), ('show', 'a person'), ('click', .04, .065), ('wait', 5),
]
LOWER = [('move', .5, .3), ('wheel', 20), ('wait', 1), ('wheel', -3), ('wait', 2)]
TRAILER = [
    ('stand in', True), ('move', .5, .3), ('wheel', -3), ('wait', 2), ('click', .08, .79), ('wait', 7), ('show', 'a trailer'), ('watch', 4), ('wait', 8), ('show', 'still the trailer'), ('key', 'esc'), ('wait', 3), ('show', 'back from it'),
    *LOWER, ('click', .08, .79), ('wait', 52), ('show', 'after it ended'),
    ('stand in', False), *LOWER, ('click', .08, .79), ('wait', 22), ('browser',), ('wait', 2), ('show', 'where YouTube says no'),
]
PICK = [*title('glass'), ('click', .174, .58), ('wait', 2), ('show', 'the versions'), ('click', .5, .53), ('wait', 4), ('show', 'the page with 4K picked'), *plays('the picked 4K')]
# The last version's own card on opening, then the update it brings.
UPGRADE = [
    *PLAIN, ('reopen',), ('when', 'Update available', 25), *PLAIN, ('show', 'version 1.0.219 opened again'),
    ('press', 'Update'), ('updated', '1.0.219'), ('wait', 12), *PLAIN, ('show', 'after the update'),
]
BACK = (.04, .052)
def down(name, turns): return ('move', .5, .3), *(step for n in range(1, turns + 1) for step in (('wheel', -1), ('wait', 1), ('show', f'{name}, {n} down'), ('lights', 'the back arrow', *BACK), ('move', .5, .3))), ('wheel', 20), ('wait', 2)
KEEPS = [
    ('stand in', True), *LOWER, ('show', 'before a trailer'), ('click', .08, .79), ('wait', 8), ('show', 'a trailer'), ('key', 'esc'), ('wait', 3), ('show', 'back by Esc'),
    ('click', .08, .79), ('wait', 6), ('click', *BACK), ('wait', 3), ('show', 'back by its arrow'), ('move', .5, .3), ('wheel', -1), ('wait', 2), ('show', 'the wheel after that'), ('wheel', 1), ('wait', 2), ('click', .08, .79), ('wait', 52), ('show', 'after it ended'), ('key', 'down'), ('wait', 2), ('show', 'after a key'),
    ('move', .5, .3), ('wheel', 20), ('wait', 1), ('wheel', -1), ('wait', 2), ('show', 'before a face'), ('press', 'Mara Ellison'), ('wait', 6), ('show', 'what it opened'), *down('it', 3), ('click', *BACK), ('wait', 4), ('show', 'back from it'),
]
BARE = [
    *title('glass'), *down('the page of glass', 5), *KEEPS, *title('nightferry'), *down('the page of nightferry', 4), ('client', 1000, 640), ('wait', 3), ('show', 'it in a small window'), *down('it in a small window', 3), *PLAIN,
    *COLLECTIONS, *down('a collection', 3), ('client', 1000, 640), ('wait', 3), ('show', 'it in a small window'), *PLAIN, ('click', *BACK), ('wait', 4), ('show', 'back from it'),
]
# The copy for everyone: before its release exists, with nothing newer there but
# a newer test, and with a newer version.
ABOUT = [('click', .945, .065), ('wait', 2), ('press', 'Settings'), ('wait', 4), ('press', 'Support & About'), ('wait', 2), ('show', 'about'), ('move', .5, .6), ('wheel', -10), ('wait', 1)]
def quiet(name, releases): return ('github', releases), ('reopen',), ('when', 'Update available', 20), *PLAIN, ('show', name), *ABOUT, *CHECK, ('show', f'{name}, asked by hand')
EVERYONE = [
    *quiet('no release yet', {'windows-test': '1.0.999'}), *quiet('only a newer test', {'embx-windows': 'now', 'windows-test': '1.0.999'}), ('see', 'Up to date'),
    ('older', '1.0.001'), ('when', 'Update available', 25), *PLAIN, ('show', 'a newer version'), ('press', 'Update'), ('updated', '1.0.001'), ('wait', 12), *PLAIN, ('show', 'after the update'), *ABOUT, *CHECK, ('see', 'Up to date'), ('github', None),
]
# The last copy for everyone, with one setting changed, to the next one.
def moves(old, *release): return [
    *HOME, ('click', .945, .065), ('wait', 2), ('press', 'Settings'), ('wait', 4), ('press', 'Appearance'), ('wait', 2), ('press', 'Poster Size'), ('wait', 2), ('press', 'Extra Large'), ('wait', 2), ('saved', 'poster_size'), *HOME, ('show', 'the old version'),
    *release, ('reopen',), ('when', 'Update available', 25), *PLAIN, ('show', 'its card'),
    ('press', 'Update'), ('updated', old), ('wait', 12), *PLAIN, ('show', 'after the update'), ('saved', 'poster_size'), ('when', 'Update available', 10), *ABOUT, *CHECK, ('see', 'Up to date'), ('show', 'about, asked by hand'), *HOME,
    *opens('last train'), ('watch', 3), *leave(), ('reopen',), ('wait', 10), *PLAIN, ('show', 'opened again'),
]
# Step 5 on a screen with no HDR and made-up speakers, in this version and the
# last one. Last Train to Orrin has a tone a side, Ember Falls and Tidewrack one
# a speaker, Winter Static is in HDR10.
SPOTS = ('colors', *((x, .3) for x in (.1, .25, .4, .5, .6, .75, .9)), (.1, .72), (.3, .72), (.5, .72))
def opens(name, wait=9): return *title(name), ('click', .1, .58), ('wait', wait)
def measured(name): return *on(.8, .91), ('wait', 2), ('move', .8, .6), ('wheel', -10), ('wait', 1), ('press', 'Stats'), ('wait', 3), ('show', f'{name}, its stats'), ('key', 'esc'), ('wait', 2)
def leave(): return ('move', .4, .4), ('key', 'esc'), ('wait', 5), ('title',)
def heard(name, film, channels, smooth=False): return *opens(film), ('show', name), ('sound', 'hear', 2, channels), ('sound', 'share'), *((('watch', 4),) if smooth else ()), *leave()
def advanced(page): return *HOME, ('click', .945, .065), ('wait', 2), ('press', 'Settings'), ('wait', 4), ('press', 'Playback'), ('wait', 2), ('move', .5, .6), ('wheel', -20), ('wait', 2), ('press', 'Advanced'), ('wait', 2), ('press', page), ('wait', 2), ('show', f'Advanced, {page}')
SOUND = [
    ('sound', 'speakers', 2), *heard('a stereo film', 'last train', 2, True), *heard('a 5.1 film on two speakers', 'ember', 2),
    ('sound', 'speakers', 6), *heard('a 5.1 film on six speakers', 'ember', 6), *heard('a lossless film on six speakers', 'tidewrack', 6), *heard('a stereo film on six speakers', 'last train', 6),
    *advanced('Audio'), ('click', .42, .265), ('wait', 2), ('show', 'Downmix on'), *heard('a 5.1 film with Downmix just turned on', 'ember', 6), ('forget', 'pref_downmix_to_stereo'), ('wait', 8), *PLAIN,
    ('sound', 'speakers', 2), *advanced('Audio'), ('press', 'Passthrough'), ('wait', 2), ('show', 'the choices'), ('press', 'Manual (choose'), ('wait', 2), ('show', 'the formats'), ('press', 'AC3 Passthrough'), ('wait', 2), ('show', 'AC3 on'), ('saved', 'passthrough'),
    *heard('AC3 passed through', 'ember', 2), *heard('a stereo film after it', 'last train', 2), ('forget', 'pref_audio_passthrough', 'pref_passthrough'), ('wait', 8), *PLAIN,
]
HDR = [
    *opens('winter', 12), ('move', .4, .4), ('wait', 6), ('show', 'an HDR film'), SPOTS, ('watch', 2), *measured('an HDR film'), *leave(),
]
CLAIMS = [
    ('hdr', 0), *opens('winter', 12), ('move', .4, .4), ('wait', 6), ('show', 'HDR off in Windows'), SPOTS, ('hdr', 2), ('watch', 4), ('wait', 3), ('show', 'HDR turned on in Windows during it'), SPOTS, *measured('HDR on'),
    ('hdr', 0), ('watch', 4), ('wait', 3), SPOTS, *measured('HDR off again'), *leave(),
    ('hdr', 2), *opens('last train'), ('show', 'a normal film with HDR on'), *leave(),
    *advanced('Video & Decoding'), ('press', 'My screen is not HDR'), ('wait', 2), ('show', 'My screen is not HDR'), *opens('winter', 12), ('move', .4, .4), ('wait', 6), ('show', "HDR on, but the screen isn't"), SPOTS, *measured("HDR on, but the screen isn't"), *leave(),
    *advanced('Video & Decoding'), ('press', 'My screen is not HDR'), ('wait', 2), ('press', 'Auto HDR Switching'), ('wait', 2), ('show', 'the choices'), ('press', 'Always'), ('wait', 2), ('hdr', 0), *opens('winter', 14), ('hdr',), *measured('HDR turned on by the film'), *leave(), ('hdr',),
    *opens('last train'), ('hdr',), *leave(), ('reopen',), ('wait', 10), *PLAIN, *opens('winter', 14), ('show', 'the real screen, asked to turn HDR on'), SPOTS, *leave(), ('forget', 'auto_hdr'), ('wait', 8), *PLAIN,
]
LANGUAGE = [*HOME, ('press', 'Movies'), ('wait', 2), ('move', .5, .6), ('wait', 1), ('show', 'the libraries'), ('press', 'Movies (Non-English)'), ('wait', 6), ('press', 'Browse'), ('wait', 5), ('press', 'Filter'), ('wait', 2), ('show', 'the filters'), ('press', 'Audio Language'), ('wait', 3), ('show', 'the languages'), ('press', 'Korean'), ('wait', 3), ('key', 'esc'), ('wait', 1), ('key', 'esc'), ('wait', 3), ('show', 'Korean films')]
# What came in from the TV: Continue Watching when Next Up fails and when it's
# late, the progress bar with its marks, the menu rows and the ring on a card.
MISSING = [
    ('next up', 'fails'), *SIGN_IN[:-1], *PLAIN, ('show', 'Home with no Next Up'), ('next up', ''), ('wait', 55), ('show', 'Home a minute later'),
    ('next up', 'late'), ('reopen',), ('wait', 6), *PLAIN, ('show', 'Home with Next Up late'), ('wait', 14), ('show', 'Home after it came'), ('next up', ''),
]
BAR = [
    *opens('paper moons', 14), ('move', .5, .5), ('wait', 1), ('type', ' '), ('wait', 1), *on(.8, .78), ('wait', 3), ('move', .5, .6), ('wait', .5), ('show', 'the progress bar'), *((step) for y in (.77, .775, .78, .785, .79, .795, .8, .805, .81) for step in (('move', .5, .6 + y / 100), ('line', y))),
    *on(.8, .91), ('wait', 1), ('show', 'the playback menu'), *(('steady', .8, y, z) for y, z in ((.4, .46), (.46, .52), (.52, .63), (.63, .69))), ('key', 'esc'), ('wait', 1), *leave(),
    *HOME, ('move', .5, .8), ('wheel', -1), ('wait', 2), ('lights', 'a card', .3, .6), ('lights', 'a card', .5, .8),
]
# What Home, a library, the player and Theme Colors took over from the TV.
NAME = ('read', 0, .1, .5, .36)
def library(tab, name): return [*HOME, ('press', tab), ('wait', 2), ('move', .5, .6), ('wait', 1), ('press', name), ('wait', 8), ('show', name), NAME, ('move', .5, .7), ('wait', 1), ('wheel', -1), ('wait', 3), ('show', f'{name}, a row down'), NAME]
def timeline(name): return [*title('orbit'), ('click', .1, .58), ('wait', 12), *on(.6, .78), ('wait', 3), *over(.3, .7), *(('line', y) for y in (.765, .77, .775, .78, .785, .79, .795)), *over(.3, .7), ('show', name), *leave()]
LOOKS = [
    *HOME, ('move', .99, .99), ('wait', 3), ('show', 'Home'), NAME, *(step for x in (.3, .5, .7) for step in (('move', x, .68), ('wait', 1.5), NAME)),
    ('wheel', -1), ('wait', 3), ('show', 'Home, a row down'), NAME, ('wheel', -1), ('wait', 3), NAME, ('wheel', 20), ('wait', 3), ('move', .99, .99), ('key', 'up'), ('key', 'down'), ('wait', 2),
    *(step for w, h in ((1000, 640), (801, 563), (1901, 1003)) for step in (('client', w, h), ('wait', 3), ('show', f'Home at {w}x{h}'))), *PLAIN,
    *library('Movies', 'Movies (Non-English)'), *library('TV Shows', 'TV Shows (Anime)'),
    *HOME, ('click', .08, .065), ('wait', 4), ('colors', (.5, .01), (.5, .1), (.5, .13), (.5, .3)),
    *HOME, ('click', .945, .065), ('wait', 2), ('press', 'Settings'), ('wait', 4), ('press', 'Appearance'), ('wait', 2), ('show', 'Appearance'), ('press', 'Show title art'), ('wait', 1), *HOME, ('wait', 2), ('show', 'Home with no title art'), NAME,
    ('click', .945, .065), ('wait', 2), ('press', 'Settings'), ('wait', 4), ('press', 'Appearance'), ('wait', 2), ('press', 'Show title art'), ('wait', 1), *timeline('the player'),
    *HOME, ('click', .945, .065), ('wait', 2), ('press', 'Settings'), ('wait', 4), ('press', 'Appearance'), ('wait', 2), ('press', 'Theme Colors'), ('wait', 3), ('show', 'Theme Colors'), ('press', 'Rainbow Progress Bar'), ('wait', 2), ('show', 'the rainbow on'), ('saved', 'rainbow'), ('key', 'esc'), ('wait', 2), *timeline('the player with the rainbow'),
]
# Subtitles of each kind against the controls. The Beekeeper's Map fills the
# window, Nine Lanterns has black bars.
def pick(name, x=.68, y=.91): return *on(x, y), ('wait', 1.5), ('key', 'enter'), ('wait', 1.5), ('press', name), ('wait', 4)
def both(name): return ('lines', name, False), ('lines', name, True)
def kinds(film): return [step for language, kind in (('English', 'text'), ('German', 'styled'), ('Spanish', 'picture')) for step in (*pick(language), *both(f'{film}, {kind}'))]
def appearance(*choices): return *on(.68, .91), ('wait', 1.5), ('press', 'Appearance'), ('wait', 1.5), *(step for row, choice in choices for step in (*((('move', .8, .6), ('wheel', -10), ('wait', 1)) if row == 'Position' else ()), ('press', row), ('wait', 1.5), ('press', choice), ('wait', 1.5)))
SUBTITLES = [
    *opens('beekeeper'), *kinds('fills the window'),
    *pick('English'), ('type', 'f'), ('wait', 3), *both('full screen, text'), *pick('Spanish', .78, .947), *both('full screen, picture'), ('type', 'f'), ('wait', 3), *pick('English'),
    ('client', 1000, 640), ('wait', 3), *both('1000x640'), ('client', 801, 563), ('wait', 3), *both('801x563'), *PLAIN,
    *appearance(('Size', 'XL')), ('show', 'a bigger size'), ('lines', 'bigger, the menu still open', True), ('key', 'esc'), ('wait', 1), ('key', 'esc'), ('wait', 1), *both('bigger'),
    *appearance(('Position', 'Higher')), ('show', 'the position'), ('lines', 'Higher, the menu still open', True), ('key', 'esc'), ('wait', 1), ('key', 'esc'), ('wait', 1), *both('Higher'), *pick('German'), *both('Higher, styled'), *pick('English'),
    *appearance(('Position', 'Bottom')), ('key', 'esc'), ('wait', 1), ('key', 'esc'), ('wait', 1), *both('Bottom again'), *over(.5, .5), ('key', 'esc'), ('wait', 5), ('title',),
    *opens('nine'), *pick('English'), ('lines', 'the next film', False), *leave(),
    ('second', '107', 4), ('wait', 8), *PLAIN, *opens('beekeeper'), *pick('English'), ('show', 'two'), *both('two at once'), *pick('Off'), *both('only the second'), *leave(),
    ('set', 'video_renderer', 'inApp'), ('wait', 8), *PLAIN, *opens('nine'), *kinds('drawn in the app'), *leave(),
]
# A title's page of each type, from its top to its end.
SIZES = (('1366', ('client', 1366, 705)), ('1920', ('maximize',)), ('1000', ('client', 1000, 640)), ('801', ('client', 801, 563)))
def scrolled(name): return ('wheel', 40), ('wait', 2), ('move', .995, .995), ('wait', 1), ('page', f'{name}, top'), ('move', .5, .6), ('wheel', -1), ('wait', 2), ('page', f'{name}, one notch', True), ('wheel', -2), ('wait', 2), ('page', f'{name}, three notches', True), ('wheel', -30), ('wait', 3), ('page', f'{name}, its end')
PAGES = [step for name, item in (('movie', '101'), ('dark movie', '103'), ('show', '201'), ('season', '201s1'), ('episode', '201s1e2')) for step in (
    ('open', f'embx://item?id={item}'), ('wait', 14), *(part for wide, size in SIZES for part in (('restore',), size, ('wait', 3), ('move', .5, .6), *scrolled(f'{name} at {wide}'))))]
# The subtitle picked last time, on the first film after opening the app.
REMEMBERED = [
    *opens('nine'), *pick('English'), *appearance(('Size', 'XL')), ('key', 'esc'), ('wait', 1), ('key', 'esc'), ('wait', 1), ('lines', 'picked by hand', False), *leave(), ('second', '107', 4), ('wait', 8), *PLAIN,
    ('set', 'video_renderer', 'inApp'), ('wait', 8), *PLAIN, *(step for n in range(1, 9) for step in (*opens('nine'), ('lines', f'remembered, start {n}', False), *leave(), ('reopen',), ('wait', 8), *PLAIN)),
]
# The language already on, picked once more after opening the app again, first
# as it is and then after a film left with its subtitles off.
def again(name): return *opens('nine'), ('lines', f'{name}, nothing pressed', False), *on(.68, .91), ('wait', 1.5), ('show', f'{name}, the menu'), ('key', 'enter'), ('wait', 1.5), ('show', f'{name}, the languages'), ('press', 'English'), ('wait', 4), *both(f'{name}, picked again'), *on(.68, .91), ('wait', 1.5), ('key', 'enter'), ('wait', 1.5), ('show', f'{name}, the languages after'), ('key', 'esc'), ('wait', 1), ('key', 'esc'), ('wait', 1), *leave()
def again_with(restart): return [
    *opens('nine'), *pick('English'), ('lines', 'picked by hand', False), *leave(), restart, ('wait', 8), *PLAIN, *again('opened again'),
    ('second', '107', 4), ('wait', 8), *PLAIN, *opens('beekeeper'), *pick('English'), *pick('Off'), *leave(), ('reopen',), ('wait', 8), *PLAIN, *again('after Off'),
]
def large(restart): return [
    *opens('nine'), *pick('English'), *appearance(('Size', 'XL')), ('key', 'esc'), ('wait', 1), ('key', 'esc'), ('wait', 1), ('lines', 'picked by hand', False), *leave(), restart, ('wait', 8), *PLAIN,
    *opens('nine'), *kinds('XL, opened again'), *leave(), ('reopen',), ('wait', 8), *PLAIN, *opens('nine'), *pick('English'), ('lines', 'XL, from Spanish', False), *leave(), ('reopen',), ('wait', 8), *PLAIN, *again('XL, once more'),
]
STEPS = {
    'again large': [*SIGN_IN, *PLAIN, *large(('reopen',))],
    'again large in the app': [*SIGN_IN, *PLAIN, *large(('set', 'video_renderer', 'inApp'))],
    'again': [*SIGN_IN, *PLAIN, *again_with(('reopen',))],
    'again in the app': [*SIGN_IN, *PLAIN, *again_with(('set', 'video_renderer', 'inApp'))],
    'pages': [*SIGN_IN, *PLAIN, *PAGES],
    'remembered': [*SIGN_IN, *PLAIN, *REMEMBERED],
    'subtitles': [*SIGN_IN, *PLAIN, *SUBTITLES],
    'starts': [*SIGN_IN, *PLAIN, ('starts', 60)],
    'looks': [*SIGN_IN, *PLAIN, *LOOKS],
    'search': [*SIGN_IN, *PLAIN, *SEARCH],
    'films': [*SIGN_IN, *PLAIN, *LANGUAGE, *HDR, *opens('last train'), ('show', 'a normal film'), ('watch', 3), *leave(), *SETTINGS],
    'everyone': [*SIGN_IN, *PLAIN, *EVERYONE],
    'moves': [*SIGN_IN, *PLAIN, *moves('1.0.226', ('github', {'embx-windows': '1.0.244'})), ('github', None)],
    'live': [*SIGN_IN, *PLAIN, *moves('1.0.226')],
    'update': [*SIGN_IN, *PLAIN, *moves('1.0.241')],
    'lab': [*MISSING, *BAR, *LANGUAGE, *HOME, *SETTINGS],
    'last': [*SIGN_IN, *PLAIN, *SOUND],
    'hdr': [*SIGN_IN, *PLAIN, *HDR, *CLAIMS],
    'this': [*SIGN_IN, *PLAIN, *SOUND],
}[os.environ.get('WALK', 'this')]
# From the last test by its own card: STEPS = [*SIGN_IN, *UPGRADE, *BARE]
# With the card on opening and every copy: STEPS = [*SIGN_IN, *CARD, *COPIES, *MENU, *PAGE, *TRAILER]
# The pages with no top bar, without the update: STEPS = [*SIGN_IN, *PLAIN, *BARE]
# Every step: STEPS = [*SIGN_IN, *ROWS, *PILLS, *SECTIONS, *SEARCH, *CAST, *DELAYS, *CALENDAR, *KIDS, ('client', 1278, 672), ('move', .5, .3), ('wait', 1), *LIBRARY, *COLLECTIONS, *HOME, *SETTINGS, *CHECK, ('show', 'no update'), ('see', 'Up to date'), *UPDATE]
