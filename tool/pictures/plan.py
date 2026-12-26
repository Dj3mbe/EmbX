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
page('/library/4?name=Movies', 'phone-library'); side('phone-library'); back()
page('/item/101', 'phone-movie-bright')
play = find('Resume from', 'text', exact=False)
if play and not find('Restart', 'text'):
    # The buttons under Play are pictures alone, so they go by place
    for x, name in ((341, 'phone-movie-tracks'), (937, 'phone-movie-more')):
        tap_at(x, play[1] + 163); shot(name); back()
side('phone-movie')
swipe(1000); shot('phone-movie-bright-s1'); back()
page('/item/103', 'phone-movie-dark'); swipe(1000); shot('phone-movie-dark-s1'); back()
page('/settings', 'phone-settings'); side('phone-settings'); back()
page('/calendar', 'phone-calendar'); side('phone-calendar'); back()
page('/search?query=lan', 'phone-search'); side('phone-search'); back()
page('/item/201', 'phone-show'); swipe(1500); shot('phone-show-s1'); swipe(-3000)
side('phone-show')
if tap('Season 2', 'text'): shot('phone-show-season-2')
back()
page('/item/301', 'phone-person'); side('phone-person'); swipe(900); shot('phone-person-s1'); back()
page('/item/402', 'phone-collection'); side('phone-collection'); swipe(900); shot('phone-collection-s1'); back()
page('/item/501', 'phone-playlist'); side('phone-playlist'); back()
page('/item/201s1e4', 'phone-episode'); side('phone-episode'); swipe(900); shot('phone-episode-s1'); swipe(-1800)
tap('Resume', 'text', exact=False)
time.sleep(24); sh('input tap 300 500'); time.sleep(1.2); shot('phone-player')
for x, name in ((826, 'phone-subtitles'), (1015, 'phone-audio')):
    time.sleep(9); sh('input tap 300 500'); time.sleep(1); sh(f'input tap {x} 974'); time.sleep(3); shot(name)
    sh('input keyevent KEYCODE_BACK'); time.sleep(1)
back()
long('phone')
start('phone', sign_in=False)
shot('phone-signin')
# Someone who picked their own tabs, colours and Home: these stay as they are
start('phone', prefs={'pref_bottom_navbar_tabs': 'search,libraries,favorites', 'embx_accent_color': 'teal', 'pref_merge_continue_watching_next_up': True})
shot('phone-kept-home'); side('phone-kept-home')
page('/library/4?name=Movies', 'phone-kept-library'); back()
page('/item/101', 'phone-kept-movie'); back()
page('/settings', 'phone-kept-settings'); back()
# Home over the brightest film there is
hidden = json.dumps({i: '2030-01-01T00:00:00.000Z' for i in ('201s1e4', '106', '204s2e2')})
start('phone', prefs={'hidden_continue_watching_items': hidden})
shot('phone-home-bright')
# The smallest screen phones commonly have
start('phone', '1080x2340', 480)
side('phone-small-home')
start('phone', '1600x2560', 320)
shot('phone-tablet-home'); side('phone-tablet-home')
for route, name in (('/item/101', 'movie'), ('/item/201', 'show'), ('/item/201s1e4', 'episode'), ('/item/301', 'person'),
                    ('/item/402', 'collection'), ('/item/501', 'playlist'), ('/library/4?name=Movies', 'library'),
                    ('/search?query=lan', 'search'), ('/settings', 'settings'), ('/calendar', 'calendar')):
    page(route, f'phone-tablet-{name}'); side(f'phone-tablet-{name}'); back()
long('phone-tablet')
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
sh('input keyevent KEYCODE_DPAD_DOWN'); time.sleep(1.2); d = shot('tv-player'); time.sleep(12)
at = [i['rect'] for i in d['items'] if i['label'] == 'Subtitles' and i['kind'] == 'text']
sh('input keyevent KEYCODE_DPAD_DOWN'); time.sleep(1.2)
if at: sh(f'input tap {(at[0][0] + at[0][2]) // 2} {(at[0][1] + at[0][3]) // 2}'); time.sleep(2.5)
shot('tv-player-buttons')
