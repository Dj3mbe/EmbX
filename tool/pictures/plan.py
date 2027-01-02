# Phone
def you(): return tap('You', 'text') or tap('You', 'tip')
def side(name): turn(True); shot(f'{name}-sideways'); turn(False)
def long(device):
    """A text too long for its page, cut and opened, both ways up."""
    for route, name in (('/item/104', 'movie'), ('/item/205', 'show'), ('/item/205s1e2', 'episode'), ('/item/305', 'person'), ('/item/403', 'collection')):
        name = f'{device}-long-{name}'
        page(route, name); turn(True)
        at = find('… More', 'text', exact=False)
        if at and at[1] > 700: swipe(300, x=1200, y=800)
        shot(f'{name}-sideways'); tap('… More', 'text', exact=False); shot(f'{name}-sideways-open')
        turn(False); shot(f'{name}-open'); back()
def controls(quiet=9):
    time.sleep(quiet); sh('input tap 300 500'); time.sleep(1.2)
    # They were still up, and the tap put them away
    if not find('Ends at', 'text', exact=False): sh('input tap 300 500'); time.sleep(1.2)
def player(device, spots):
    """The player after Resume, on its side and upright. The older player's buttons are icons, so they go by place."""
    def press(name, spot=None):
        if tap(name, 'text', wait=3): return True
        if spot in spots: sh('input tap %d %d' % spots[spot]); time.sleep(3)
        return spot in spots
    controls(24); shot(f'{device}-player')
    for name in ('Subtitles', 'Audio'):
        controls()
        if press(name, name): shot(f'{device}-{name.lower()}')
        sh('input keyevent KEYCODE_BACK'); time.sleep(1)
    controls()
    if tap('Subtitles', 'text', wait=3) and tap('Style', 'text', wait=3):
        shot(f'{device}-subtitle-style'); tap('Size', 'text', wait=3); shot(f'{device}-subtitle-size')
        for _ in range(3): sh('input keyevent KEYCODE_BACK'); time.sleep(1)
    controls()
    if tap('Playback', 'text', wait=3):
        shot(f'{device}-playback'); at = find('Aspect', 'text')
        if at:
            for _ in range(5): swipe(500, x=at[0], y=900)
            shot(f'{device}-playback-end')
        tap('Orientation Lock', 'text', wait=3)
        sh('input keyevent KEYCODE_BACK'); time.sleep(1)
    else: sh('input tap %d %d' % spots['Turn'])
    time.sleep(5); controls(); shot(f'{device}-player-upright')
    controls()
    if press('Subtitles', 'Upright subtitles'): shot(f'{device}-subtitles-upright')
    sh('input keyevent KEYCODE_BACK'); time.sleep(1)
def show_filter():
    """On a phone the Filter button starts past the right edge, so the row is pulled along."""
    at = None if find('Filter', 'text') else find('Browse', 'text')
    if at: sh(f'input swipe {at[0] + 200} {at[1]} {at[0] - 500} {at[1]} 400'); time.sleep(1.5)
    return bool(at)
def exit_box(device):
    """The box asking to leave. On a TV, Back first walks up to the top bar."""
    for _ in range(3):
        sh('input keyevent KEYCODE_BACK'); time.sleep(1.5); do('settle', seconds=4)
        if find('Exit', 'text'):
            shot(f'{device}-exit'); sh('input keyevent KEYCODE_BACK'); time.sleep(1.5)
            return
if want('phone', 'home'):
    start('phone')
    shot('phone-home'); side('phone-home')
    you(); shot('phone-you'); back()
    if not tap('Libraries', 'text'): you(); tap('Libraries', 'text')
    shot('phone-libraries'); back()
    if tap('For You', 'text'):
        shot('phone-for-you'); back()
        tap('Movies', 'text'); shot('phone-movies-tab'); tap('TV Shows', 'text'); tap('Home', 'text')
    swipe(1200); shot('phone-home-s1')
    # Turned and back, the same rows are still there
    side('phone-home-s1'); shot('phone-home-s1-back'); swipe(-2400)
def by_title(name):
    """The library in letter order, where the page has a button for it."""
    if tap('Release Date', 'text', wait=3) and tap('Title', 'text'): shot(name); return True
def library(device, letter):
    """[letter] is where N is among the letters down the right side."""
    page('/library/4?name=Movies&kind=movies', f'{device}-library'); side(f'{device}-library')
    if tap('Recommended', 'text'):
        time.sleep(3); shot(f'{device}-library-recommended'); side(f'{device}-library-recommended'); swipe(900)
        shot(f'{device}-library-recommended-s1'); swipe(-1800); tap('Browse', 'text')
    if tap('Release Date', 'text', wait=3): shot(f'{device}-library-sort'); sh('input keyevent KEYCODE_BACK'); time.sleep(1)
    if show_filter(): shot(f'{device}-library-buttons')
    if tap('Filter', 'text', wait=3):
        shot(f'{device}-library-filter'); side(f'{device}-library-filter'); tap('Decade', 'text', wait=3); tap('1960s', 'text', wait=3)
        shot(f'{device}-library-filter-decade'); tap('All filters', 'text', wait=3); tap('Done', 'text'); shot(f'{device}-library-nothing')
        side(f'{device}-library-nothing'); tap('Clear filters', 'text')
    if by_title(f'{device}-library-title'):
        sh('input tap %d %d' % letter); time.sleep(4); shot(f'{device}-library-letter-none')
    back()
    page('/library/6?name=Every%20Movie%20There%20Is&kind=movies', f'{device}-big')
    if by_title(f'{device}-big-title'):
        sh('input tap %d %d' % letter); time.sleep(5); shot(f'{device}-big-letter'); side(f'{device}-big-letter')
    if tap('Search this library...', exact=False):
        time.sleep(1); sh('input text harb'); time.sleep(20); shot(f'{device}-big-search'); side(f'{device}-big-search')
        sh('input text zz'); time.sleep(3); shot(f'{device}-big-search-none'); sh('input keyevent KEYCODE_BACK'); time.sleep(1); sh('input keyevent KEYCODE_BACK'); time.sleep(2)
        shot(f'{device}-big-search-closed')
    back()
    page('/favorites', f'{device}-favorites'); side(f'{device}-favorites'); back()
    page('/genre/Drama?genreId=gDrama', f'{device}-genre'); back()
    page('/library/5000?name=Collections', f'{device}-collections'); back()
def search(device):
    page('/search?query=lan', f'{device}-search'); side(f'{device}-search')
    if tap('Movies 1', 'text') or tap('Movies: 1', 'text'): shot(f'{device}-search-movies')
    back()
    page('/search?query=the', f'{device}-search-many'); swipe(1200); shot(f'{device}-search-many-s1'); back()
    page('/search?query=zzz', f'{device}-search-none'); back()
    page('/search', f'{device}-search-empty'); side(f'{device}-search-empty'); back()
def languages(device, key='7', title='Movies', kind='movies', name='languages'):
    """The Audio Language filter, in the libraries made for it."""
    page(f'/library/{key}?name={title}%20(Non-English)&kind={kind}', f'{device}-{name}-library')
    tap('Browse', 'text'); show_filter()
    if tap('Filter', 'text', wait=3):
        shot(f'{device}-{name}-filter'); tap('Audio Language', 'text', wait=3); tap('Korean', 'text', wait=3)
        shot(f'{device}-{name}-picked')
        for _ in range(2): sh('input keyevent KEYCODE_BACK'); time.sleep(2)
        time.sleep(3); shot(f'{device}-{name}-korean')
    back()
if want('phone', 'library'):
    if ONLY: start('phone')
    library('phone', (1045, 1300)); search('phone')
if want('phone', 'small'):
    if ONLY: start('phone')
    exit_box('phone'); languages('phone')
    languages('phone', '8', 'TV%20Shows', 'tvshows', 'languages-shows')
if want('phone', 'title'):
    if ONLY: start('phone')
    page('/item/101', 'phone-movie-bright')
    play = find('Resume from', 'text', exact=False)
    if play and not find('Restart', 'text'):
        # The buttons under Play are pictures alone, so they go by place
        for x, name in ((341, 'phone-movie-tracks'), (937, 'phone-movie-more')):
            tap_at(x, play[1] + 163); shot(name); back()
    side('phone-movie')
    swipe(1000); shot('phone-movie-bright-s1'); back()
    page('/item/103', 'phone-movie-dark'); swipe(1000); shot('phone-movie-dark-s1'); back()
    page('/item/201', 'phone-show'); swipe(1500); shot('phone-show-s1'); swipe(-3000)
    side('phone-show')
    if tap('Season 2', 'text'): shot('phone-show-season-2')
    back()
    page('/item/301', 'phone-person'); side('phone-person'); swipe(900); shot('phone-person-s1'); back()
    page('/item/402', 'phone-collection'); side('phone-collection'); swipe(900); shot('phone-collection-s1'); back()
    page('/item/501', 'phone-playlist'); side('phone-playlist'); back()
    page('/item/201s1e4', 'phone-episode'); side('phone-episode'); swipe(900); shot('phone-episode-s1'); back()
    long('phone')
def tap_any(names, **how):
    """The first of [names] on screen: what a page is called now, then what it was."""
    return any(tap(name, 'text', **how) for name in names)
def scroll_to(names):
    """Down the page until one of [names] is clear of its foot."""
    for _ in range(5):
        at = next(filter(None, (find(name, 'text') for name in names)), None)
        if at and at[1] < 2000: return
        swipe(600)
def settings(device, search):
    page('/settings', f'{device}-settings'); side(f'{device}-settings'); back()
    # The older Settings had these in a strip along the top, and Subtitles under Playback
    for name, older, inside in (('General', 'General', None), ('Appearance', 'Appearance', ('Home Sections', 'Home Screen')), ('Playback', 'Playback', ('Advanced', 'Player')),
                                ('Subtitles', 'Playback', None), ('Account & Server', 'Account', None), ('Support & About', 'About', None)):
        do('push', route='/settings'); time.sleep(1); do('settle', seconds=8)
        if not tap(name, 'text', wait=4) and older != name:
            tap(older, 'text', wait=4)
            if name == 'Subtitles': tap(name, 'text', wait=4)
        name = f"{device}-settings-{name.split(' ')[0].lower()}"
        time.sleep(1); shot(name); side(name)
        if inside: scroll_to(inside)
        if inside and tap_any(inside, wait=4): shot(f'{name}-inside'); side(f'{name}-inside')
        back()
    do('push', route='/settings'); time.sleep(1); do('settle', seconds=8)
    if not tap('Search settings', wait=3): tap_at(*search)
    shot(f'{device}-settings-search'); sh('input text subt'); time.sleep(2); do('settle', seconds=4); shot(f'{device}-settings-search-results')
    sh('input text zz'); time.sleep(2); shot(f'{device}-settings-search-none')
    back()
if want('phone', 'settings'):
    if ONLY: start('phone')
    settings('phone', (980, 160))
    for label, name in (('Theme Colors', 'colors'), ('Bottom Bar Tabs', 'tabs'), ('Poster Size', 'posters')):
        do('push', route='/settings'); time.sleep(1); do('settle', seconds=8)
        if tap('Appearance', 'text', wait=4) and tap(label, 'text', wait=4):
            time.sleep(1); shot(f'phone-settings-{name}'); side(f'phone-settings-{name}')
        do('go', route='/home'); time.sleep(1); do('settle', seconds=6)
    page('/calendar', 'phone-calendar'); side('phone-calendar'); back()
def previews(device):
    """Settings with the live preview left on: none on plain pages, the right one on the pages that change a look."""
    for path in (('General',), ('Appearance',), ('Appearance', 'Home Sections|Home Screen'), ('Appearance', 'Theme Colors|Details Page'), ('Appearance', 'Bottom Bar Tabs|Libraries'), ('Playback', 'Advanced|Player'), ('Subtitles',)):
        do('push', route='/settings'); time.sleep(1); do('settle', seconds=8)
        for labels in path:
            labels = labels.split('|')
            scroll_to(labels)
            tap_any(labels)
        name = f"{device}-preview-{path[-1].split('|')[-1].split(' ')[0].lower()}"
        time.sleep(3); shot(name); side(name)
        do('go', route='/home'); time.sleep(1); do('settle', seconds=6)
if want('phone', 'previews'):
    for name, size in (('phone', ()), ('phone-tablet', ('1600x2560', 320))):
        start('phone', *size, prefs={'pref_settings_preview_hidden': False}); previews(name)
def small_pages(device):
    page('/calendar', f'{device}-calendar-shows'); side(f'{device}-calendar-shows')
    if tap('22', 'text'): shot(f'{device}-calendar-empty-day')
    if tap('26', 'text'): shot(f'{device}-calendar-last-day')
    if tap('Trending', 'text'): shot(f'{device}-calendar-trending'); side(f'{device}-calendar-trending')
    back()
    do('push', route='/settings'); time.sleep(1); do('settle', seconds=8)
    if tap('Appearance', 'text'):
        tap('Details Page', 'text', wait=3)
        for _ in range(4):
            if find('Show Full Descriptions', 'text'): break
            swipe(700)
        shot(f'{device}-details-settings')
    for section in ('Appearance', 'Account & Server'):
        do('go', route='/home'); time.sleep(1); do('push', route='/settings'); time.sleep(1); do('settle', seconds=6)
        if not tap(section, 'text') or not tap('Change Avatar', 'text', wait=3): continue
        time.sleep(2); shot(f'{device}-avatars')
        sh('input swipe 800 900 250 900 150'); time.sleep(2); shot(f'{device}-avatars-swiped'); side(f'{device}-avatars')
        break
    # Out of Settings, however deep
    do('go', route='/home'); time.sleep(1); do('settle', seconds=6)
    # Leaves the app on the form
    page('/login?serverId=shotsserver', f'{device}-login'); side(f'{device}-login')
if want('phone', 'pages'):
    if ONLY: start('phone')
    you(); shot('phone-avatar-menu'); side('phone-avatar-menu'); back()
    small_pages('phone')
    start('phone', prefs={'pref_detail_full_descriptions': True})
    for route, name in (('/item/104', 'movie'), ('/item/205', 'show'), ('/item/305', 'person'), ('/item/403', 'collection')):
        page(route, f'phone-full-{name}'); back()
    start('phone', '1080x1920', 480); small_pages('phone-small')
    start('phone', '1600x2560', 320); small_pages('phone-tablet')
if want('player'):
    if ONLY: start('phone')
    page('/item/201s1e4', 'phone-episode-before-play'); tap('Resume', 'text', exact=False)
    player('phone', {'Subtitles': (826, 974), 'Audio': (1015, 974), 'Turn': (1960, 974), 'Upright subtitles': (557, 2250)})
if want('phone', 'settings'):
    start('phone', sign_in=False)
    shot('phone-signin')
if want('phone', 'kept'):
    # Someone who picked their own tabs, colours and Home: these stay as they are
    start('phone', prefs={'pref_bottom_navbar_tabs': 'search,libraries,favorites', 'embx_accent_color': 'teal', 'pref_merge_continue_watching_next_up': True})
    shot('phone-kept-home'); side('phone-kept-home')
    page('/library/4?name=Movies', 'phone-kept-library'); back()
    page('/item/101', 'phone-kept-movie'); back()
    page('/settings', 'phone-kept-settings'); back()
    # Someone with an old look saved: a phone draws EmbX's over it
    start('phone', prefs={'app_theme_id': 'eightbitHero', 'pref_detail_screen_style': 'nouveau', 'pref_navbar_position': 'left', 'pref_home_rows_style': 'v2', 'pref_library_style': 'modern'})
    shot('phone-old-look-home'); side('phone-old-look-home')
    page('/library/4?name=Movies', 'phone-old-look-library'); back()
    page('/item/101', 'phone-old-look-movie'); back()
    page('/settings', 'phone-old-look-settings'); back()
if want('phone', 'home'):
    # Home over the brightest film there is
    hidden = json.dumps({i: '2030-01-01T00:00:00.000Z' for i in ('201s1e4', '106', '204s2e2')})
    start('phone', prefs={'hidden_continue_watching_items': hidden})
    shot('phone-home-bright')
# The smallest screen phones commonly have
if want('phone', 'home', 'player', 'library'): start('phone', '1080x2340', 480)
if want('phone', 'home'): side('phone-small-home')
if want('phone', 'library'): page('/library/4?name=Movies&kind=movies', 'phone-small-library'); side('phone-small-library'); back()
if want('player'):
    page('/item/201s1e4', 'phone-small-episode'); tap('Resume', 'text', exact=False)
    player('phone-small', {'Subtitles': (826, 974), 'Audio': (1015, 974), 'Turn': (1960, 974)}); back()
TABLET = {'title': (('/item/101', 'movie'), ('/item/201', 'show'), ('/item/201s1e4', 'episode'), ('/item/301', 'person'), ('/item/402', 'collection'), ('/item/501', 'playlist')),
          'settings': (('/calendar', 'calendar'),)}
if want('phone', 'home', 'player', 'library', *TABLET): start('phone', '1600x2560', 320)
if want('phone', 'home'): shot('phone-tablet-home'); side('phone-tablet-home')
for group, pages in TABLET.items():
    if not want('phone', group): continue
    for route, name in pages: page(route, f'phone-tablet-{name}'); side(f'phone-tablet-{name}'); back()
if want('phone', 'title'): long('phone-tablet')
if want('phone', 'settings'): settings('phone-tablet', (1530, 110))
if want('phone', 'library'): library('phone-tablet', (1560, 1300)); search('phone-tablet')
if want('player'):
    page('/item/201s1e4', 'phone-tablet-episode-before-play'); tap('Resume', 'text', exact=False)
    player('phone-tablet', {'Turn': (2149, 1528)}); back()
def picked(name, **look):
    """What is drawn in the Selected colour: a library's page buttons, the picked letter, a person's buttons and the saved avatar's tick."""
    down, right, left, ok, up = ('KEYCODE_DPAD_' + k for k in ('DOWN', 'RIGHT', 'LEFT', 'CENTER', 'UP'))
    look = {f'embx_selected_{k}': v for k, v in look.items()}
    start('tv', '1920x1080', 320, prefs={**look, 'library_sort_by_6': 'name'})
    for route, title in (('/library/4?name=Movies&kind=movies', 'movies'), ('/library/7756?name=TV%20Shows&kind=tvshows', 'tvshows')):
        page(route, f'{name}-{title}-recommended')
        if tap('Browse', 'text'): time.sleep(3); shot(f'{name}-{title}-browse')
        do('go', route='/home'); time.sleep(1); do('settle', seconds=6)
    page('/library/6?name=Every%20Movie%20There%20Is', f'{name}-letters')
    key(down); key(right, 12); key(down, 3); key(ok); time.sleep(3); key(left); key(right, 12); shot(f'{name}-letter-picked')
    do('go', route='/home'); time.sleep(1); do('settle', seconds=6)
    page('/item/301', f'{name}-person'); key(down, 2); shot(f'{name}-person-down'); back()
    page('/settings', f'{name}-settings')
    if tap('Appearance', 'text') and tap('Change Avatar', 'text'):
        time.sleep(2); key(right); key(ok); time.sleep(2); key(right, 2); time.sleep(1); shot(f'{name}-avatars')
start('tv', '1920x1080', 320, prefs={'embx_rainbow_progress_bar': True, 'embx_accent_color': 'gold', 'embx_selected_color': 'graphite'})
shot('tv-rainbow-home'); page('/item/201', 'tv-rainbow-show'); page('/library/4?name=Movies&kind=movies', 'tv-rainbow-library')
page('/settings', 'tv-rainbow-settings')
if tap('Appearance', 'text') and tap('Theme Colors', 'text'): time.sleep(2); shot('tv-rainbow-colors')
if want('selected'):
    picked('tv-white', color='white')
    picked('tv-navy', color='navy')
    picked('tv-white-solid', color='white', glass=False)
NEW_CONTROLS = 'embx_lab_new_player_controls'
start('tv', '1920x1080', 320, prefs={NEW_CONTROLS: False})
shot('tv-home')
def row(name):
    """Along the row and to one below: title artwork that is ready by then, on bright pictures and dark ones."""
    for n in (1, 2):
        time.sleep(3); sh('input keyevent KEYCODE_DPAD_RIGHT'); time.sleep(3); shot(f'{name}-right-{n}')
    sh('input keyevent KEYCODE_DPAD_DOWN'); time.sleep(4); shot(f'{name}-down')
row('tv-home'); do('go', route='/home'); time.sleep(1); do('settle', seconds=6); exit_box('tv')
for library_id, title, kind in (('7', 'Movies', 'movies'), ('8', 'TV%20Shows', 'tvshows')):
    page(f'/library/{library_id}?name={title}%20(Non-English)&kind={kind}', f'tv-{kind}'); row(f'tv-{kind}'); back()
page('/search?query=lan', 'tv-search'); back()
page('/item/101', 'tv-movie-bright'); back()
page('/item/103', 'tv-movie-dark'); back()
page('/item/104', 'tv-movie-long'); key('KEYCODE_DPAD_DOWN', 2); shot('tv-movie-long-down'); back()
page('/item/205', 'tv-show-long'); back()
page('/item/206', 'tv-show-plain'); back()
page('/item/201s1', 'tv-season'); back()
page('/item/201', 'tv-show'); key('KEYCODE_DPAD_DOWN', 2); key('KEYCODE_DPAD_LEFT', 2); time.sleep(1); shot('tv-show-episodes'); key('KEYCODE_DPAD_DOWN', 2); time.sleep(1); shot('tv-show-down'); back()
page('/library/4?name=Movies', 'tv-library'); back()
languages('tv')
page('/item/301', 'tv-person'); back()
page('/item/402', 'tv-collection'); back()
page('/item/501', 'tv-playlist'); back()
page('/settings', 'tv-settings')
if tap('Appearance', 'text') and tap('Change Avatar', 'text'):
    time.sleep(2); shot('tv-avatars')
    for _ in range(3): sh('input keyevent KEYCODE_DPAD_RIGHT'); time.sleep(.3)
    time.sleep(1); shot('tv-avatars-turned')
do('go', route='/home'); time.sleep(1); do('settle', seconds=6)
page('/calendar', 'tv-calendar'); key('KEYCODE_DPAD_UP'); key('KEYCODE_DPAD_RIGHT'); key('KEYCODE_DPAD_CENTER'); time.sleep(2); shot('tv-calendar-trending')
do('go', route='/home'); time.sleep(1); do('settle', seconds=6)
page('/item/201s1e4', 'tv-episode')
tap('Resume', 'text', exact=False); time.sleep(24)
sh('input keyevent KEYCODE_DPAD_DOWN'); time.sleep(1.2); shot('tv-player'); time.sleep(12)
def tv_menu(rights, name):
    """Opens the menu that many buttons right of Play, from hidden controls."""
    sh('input keyevent KEYCODE_DPAD_DOWN'); time.sleep(1)
    for _ in range(rights): sh('input keyevent KEYCODE_DPAD_RIGHT'); time.sleep(.3)
    sh('input keyevent KEYCODE_DPAD_CENTER'); time.sleep(2); shot(name)
tv_menu(3, 'tv-player-audio'); sh('input keyevent KEYCODE_BACK'); time.sleep(14)
tv_menu(5, 'tv-player-playback'); sh('input keyevent KEYCODE_BACK'); time.sleep(14)
tv_menu(4, 'tv-player-subtitle-tracks'); sh('input keyevent KEYCODE_BACK'); time.sleep(2); shot('tv-player-subtitles')
# The player's new controls
start('tv', '1920x1080', 320, prefs={NEW_CONTROLS: True})
def keys(*names):
    for n in names: sh(f'input keyevent KEYCODE_{n}'); time.sleep(.3)
def controls_at(name, *names, quiet=7):
    """Brings the controls up from the bare picture and walks to a place in them."""
    time.sleep(quiet); keys('DPAD_DOWN', *names); time.sleep(1); shot(f'tv-new-player{name}')
UP, DOWN, LEFT, RIGHT, OK = ('DPAD_UP', 'DPAD_DOWN', 'DPAD_LEFT', 'DPAD_RIGHT', 'DPAD_CENTER')
def play(route, label):
    do('go', route='/home'); time.sleep(1); do('settle', seconds=6)
    do('push', route=route); time.sleep(3); do('settle', seconds=6)
    tap(label, 'text', exact=False); time.sleep(24)
play('/item/106', 'Resume')
controls_at('-film')
controls_at('-chapters', DOWN)
controls_at('-chapters-moved', DOWN, RIGHT, RIGHT, RIGHT)
controls_at('-on-deck', DOWN, DOWN)
controls_at('-info', DOWN, DOWN, DOWN)
controls_at('-info-open', DOWN, DOWN, DOWN, OK); keys('BACK', 'BACK', 'BACK')
controls_at('-timeline', UP)
time.sleep(7); keys(RIGHT); time.sleep(.6); shot('tv-new-player-peek')
controls_at('-pick', UP, OK, RIGHT, RIGHT, RIGHT)
keys(OK); time.sleep(1); shot('tv-new-player-return')
keys(DOWN, DOWN, LEFT, LEFT, OK); time.sleep(1); shot('tv-new-player-return-picture')
controls_at('-subtitles', RIGHT, quiet=10); keys('BACK')
time.sleep(7); keys('MENU'); time.sleep(1.5); shot('tv-new-player-playback'); keys('BACK', 'BACK')
play('/item/201s1e4', 'Resume')
controls_at('')
controls_at('-audio', RIGHT, RIGHT); keys('BACK')
controls_at('-episode-chapters', DOWN, DOWN)
controls_at('-episodes', DOWN)
keys(RIGHT, OK); time.sleep(14)
controls_at('-return-title', RIGHT)
play('/item/101', 'Resume')
controls_at('-chapters-plain', DOWN)
