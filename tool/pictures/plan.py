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
if want('phone', 'library'):
    if ONLY: start('phone')
    page('/library/4?name=Movies', 'phone-library'); side('phone-library'); back()
    page('/search?query=lan', 'phone-search'); side('phone-search'); back()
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
if want('phone', 'settings'):
    if ONLY: start('phone')
    page('/settings', 'phone-settings'); side('phone-settings'); back()
    page('/calendar', 'phone-calendar'); side('phone-calendar'); back()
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
if want('phone', 'home'):
    # Home over the brightest film there is
    hidden = json.dumps({i: '2030-01-01T00:00:00.000Z' for i in ('201s1e4', '106', '204s2e2')})
    start('phone', prefs={'hidden_continue_watching_items': hidden})
    shot('phone-home-bright')
# The smallest screen phones commonly have
if want('phone', 'home', 'player'): start('phone', '1080x2340', 480)
if want('phone', 'home'): side('phone-small-home')
if want('player'):
    page('/item/201s1e4', 'phone-small-episode'); tap('Resume', 'text', exact=False)
    player('phone-small', {'Subtitles': (826, 974), 'Audio': (1015, 974), 'Turn': (1960, 974)}); back()
TABLET = {'title': (('/item/101', 'movie'), ('/item/201', 'show'), ('/item/201s1e4', 'episode'), ('/item/301', 'person'), ('/item/402', 'collection'), ('/item/501', 'playlist')),
          'library': (('/library/4?name=Movies', 'library'), ('/search?query=lan', 'search')), 'settings': (('/settings', 'settings'), ('/calendar', 'calendar'))}
if want('phone', 'home', 'player', *TABLET): start('phone', '1600x2560', 320)
if want('phone', 'home'): shot('phone-tablet-home'); side('phone-tablet-home')
for group, pages in TABLET.items():
    if not want('phone', group): continue
    for route, name in pages: page(route, f'phone-tablet-{name}'); side(f'phone-tablet-{name}'); back()
if want('phone', 'title'): long('phone-tablet')
if want('player'):
    page('/item/201s1e4', 'phone-tablet-episode-before-play'); tap('Resume', 'text', exact=False)
    player('phone-tablet', {'Turn': (2149, 1528)}); back()
start('tv', '1920x1080', 320)
shot('tv-home')
page('/search?query=lan', 'tv-search'); back()
page('/item/101', 'tv-movie-bright'); back()
page('/item/201', 'tv-show'); back()
page('/library/4?name=Movies', 'tv-library'); back()
page('/item/301', 'tv-person'); back()
page('/item/402', 'tv-collection'); back()
page('/item/501', 'tv-playlist'); back()
page('/settings', 'tv-settings'); back()
page('/calendar', 'tv-calendar'); back()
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
