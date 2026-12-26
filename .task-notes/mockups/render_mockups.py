"""Mock-ups drawn at 1920x1080 with Chrome. Usage: python3 render_mockups.py <repo root>
Titles and artwork are invented. EmbX sizes are its design units times 1920/1150; BK's are dp times 2."""
import asyncio, hashlib, random, sys
from pathlib import Path
from playwright.async_api import async_playwright

repo = Path(sys.argv[1]).resolve()
out = Path(__file__).parent
U = 1920 / 1150
GOLD, CHECK = '#ca942b', '#00bc7d'


def art(name, wide=False):
    r = random.Random(hashlib.md5(name.encode()).hexdigest())
    h = r.randrange(360)
    w, t = (320, 180) if wide else (200, 300)
    sun = f'<circle cx="{r.randrange(40, w - 40)}" cy="{r.randrange(40, t // 2)}" r="{r.randrange(16, 40)}" fill="hsl({(h + 40) % 360} 80% 72%)" opacity=".85"/>'
    hills = ''
    for i in range(3):
        y = t * (.5 + .16 * i)
        p = ' '.join(f'{x},{y + r.randrange(-28, 28):.0f}' for x in range(0, w + 41, 40))
        hills += f'<polygon points="0,{t} {p} {w + 40},{t}" fill="hsl({(h + 12 * i) % 360} 42% {34 - 9 * i}%)"/>'
    label = '' if wide else f'<text x="100" y="262" text-anchor="middle" font-family="Inter" font-weight="800" font-size="{min(24, 280 // max(len(w_) for w_ in name.split()) if name else 24)}" fill="#fff">' + ''.join(
        f'<tspan x="100" dy="{0 if i == 0 else 25}">{x}</tspan>' for i, x in enumerate(name.upper().split()[:2])) + '</text>'
    return f'<svg viewBox="0 0 {w} {t}" preserveAspectRatio="xMidYMid slice"><rect width="{w}" height="{t}" fill="hsl({(h + 200) % 360} 45% 30%)"/>{sun}{hills}{label}</svg>'


CSS = f'''
@font-face{{font-family:Inter;font-weight:400;src:url(file://{repo}/assets/fonts/Inter-regular.otf)}}
@font-face{{font-family:Inter;font-weight:500;src:url(file://{repo}/assets/fonts/Inter-medium.otf)}}
@font-face{{font-family:Inter;font-weight:600;src:url(file://{repo}/assets/fonts/Inter-semibold.otf)}}
@font-face{{font-family:Inter;font-weight:700;src:url(file://{repo}/assets/fonts/Inter-bold.otf)}}
@font-face{{font-family:Inter;font-weight:800;src:url(file://{repo}/assets/fonts/Inter-bold.otf)}}
*{{box-sizing:border-box;margin:0}} body{{width:1920px;height:1080px;background:#060608;color:#fff;font:400 24px Inter;overflow:hidden;position:relative}}
svg{{display:block;width:100%;height:100%}} .abs{{position:absolute}}
.bar{{position:absolute;top:34px;left:0;right:0;display:flex;justify-content:center;gap:14px}}
.bar i{{font-style:normal;font-weight:600;font-size:25px;padding:13px 28px;border-radius:40px;background:#ffffff12;color:#ffffffc8}} .bar .on{{background:#ca942b55;color:#fff}}
.av{{position:absolute;right:58px;top:32px;width:58px;height:58px;border-radius:50%;background:linear-gradient(135deg,#7a4fd0,#caa24b)}}
.lg{{position:absolute;left:58px;top:20px;width:82px}}
.p{{border-radius:13px;overflow:hidden;position:relative}} .f{{outline:5px solid {GOLD};outline-offset:0}}
.row{{display:flex}} .t{{white-space:nowrap;overflow:hidden;text-overflow:ellipsis}}
.pill{{position:absolute;right:13px;top:13px;background:#000000a6;border:1.6px solid #ffffff33;border-radius:30px;height:37px;padding:0 11px;min-width:37px;font-weight:700;font-size:22.5px;display:flex;align-items:center;justify-content:center;box-shadow:0 2px 6px #0008}}
.key{{display:flex;align-items:center;justify-content:center;border-radius:12px;background:#ffffff14;font-weight:500;font-size:30px}}
'''
bar = lambda on: f'<img class="lg" src="file://{repo}/assets/images/logo_and_text.png"><div class="bar">' + ''.join(
    f'<i class="{"on" if n == on else ""}">{n}</i>' for n in ['Home', 'Movies', 'TV Shows', 'Collections', 'For You', 'Search']) + '</div><div class="av"></div>'


def poster(name, w, sub=None, focus=False, pill=None, line=None, size=22):
    h = w * 1.5
    return (f'<div style="width:{w}px;flex:none"><div class="p {"f" if focus else ""}" style="width:{w}px;height:{h}px">{art(name)}'
            + (f'<div class="pill">{pill}</div>' if pill else '') + '</div>'
            f'<div class="t" style="margin-top:14px;font-weight:600;font-size:{size}px">{name}</div>'
            + (f'<div class="t" style="margin-top:4px;font-size:{size - 2}px;color:{line and "#e3b352" or "#ffffffa6"}">{line or sub}</div>' if (sub or line) else '') + '</div>')


SHOWS = ['Harbor Nine', 'Cold Lantern', 'The Orchard', 'Saltwater', 'Night Ferry', 'Copper Hills', 'Paper Crown', 'Low Orbit', 'Glass River', 'Northbound']
FILMS = ['Star Harbor', 'Starfall Road', 'Stardust Line', 'North Star', 'Last Starlight', 'Star of Ash', 'Starless', 'Morning Star', 'Star Sailor', 'Dark Star Bay']


def search_today():
    keys = ''.join('<div class="row" style="gap:10px;margin-bottom:10px;justify-content:center">' + ''.join(
        f'<div class="key" style="width:{118 if len(k) == 1 else 200 if k != "space" else 520}px;height:73px;{"outline:4px solid " + GOLD if k == "r" else ""}">{k}</div>' for k in r) + '</div>'
        for r in ['1234567890', 'qwertyuiop', 'asdfghjkl', 'zxcvbnm', ['?123', 'space', 'Search']])
    res = ''.join(poster(n, 180, '2024') for n in FILMS[:9])
    return bar('Search') + f'''
    <div class="abs row" style="left:302px;top:140px;gap:20px"><div style="width:1190px;height:107px;border-radius:28px;background:#1b1b20;border:4px solid {GOLD};display:flex;align-items:center;padding:0 32px;font-size:37px">star<span style="width:3px;height:44px;background:{GOLD};margin-left:4px"></span></div>
    <div style="width:107px;height:107px;border-radius:50%;background:#1b1b20;display:flex;align-items:center;justify-content:center;font-size:22px;font-weight:600">Mic</div></div>
    <div class="abs" style="left:80px;top:275px;font-weight:600;font-size:25px;color:#ffffffc0">All: 24 &nbsp;&nbsp; Movies: 14 &nbsp;&nbsp; Shows: 6 &nbsp;&nbsp; People: 4</div>
    <div class="abs" style="left:80px;top:335px;font-weight:700;font-size:34px">Movies</div><div class="abs row" style="left:80px;top:395px;gap:20px">{res}</div>
    <div class="abs" style="left:250px;bottom:28px;width:1420px;padding:30px 20px 20px;border-radius:36px;background:#17171df2;border:2px solid #ffffff22">{keys}</div>'''


def search_new(empty):
    ks = 'abcdefghijklmnopqrstuvwxyz1234567890'
    grid = ''.join(f'<div class="key" style="height:66px;{"outline:4px solid " + GOLD if k == "r" and not empty or k == "a" and empty else ""}">{k}</div>' for k in ks)
    extra = ''.join(f'<div class="key" style="height:66px;grid-column:span 2;font-size:25px">{k}</div>' for k in ['space', 'delete', 'clear'])
    recent = ''.join(f'<div class="key" style="height:58px;padding:0 24px;border-radius:30px;font-size:24px">{x}</div>' for x in ['harbor', 'cold lantern', 'christmas', 'low orbit'])
    field = '<span style="color:#ffffff80">Search</span>' if empty else 'star'
    left = f'''<div class="abs" style="left:80px;top:140px;width:520px">
      <div class="row" style="gap:16px"><div style="flex:1;height:84px;border-radius:24px;background:#1b1b20;display:flex;align-items:center;padding:0 28px;font-size:34px">{field}<span style="width:3px;height:40px;background:{GOLD};margin-left:4px"></span></div>
      <div class="key" style="width:84px;height:84px;border-radius:50%;font-size:21px;font-weight:600">Mic</div></div>
      <div style="display:grid;grid-template-columns:repeat(6,1fr);gap:10px;margin-top:22px">{grid}{extra}</div>
      <div style="margin:28px 0 14px;font-weight:500;font-size:26px;color:#ffffffb8">Recent searches</div><div class="row" style="gap:12px;flex-wrap:wrap">{recent}</div></div>'''
    def shelf(title, names, top, sub):
        return (f'<div class="abs" style="left:680px;top:{top}px;font-weight:700;font-size:34px">{title}</div>'
                f'<div class="abs row" style="left:680px;top:{top + 58}px;gap:22px">' + ''.join(poster(n, 180, sub) for n in names) + '</div>')
    if empty:
        right = shelf('Trending movies', FILMS[4:10], 145, '2025') + shelf('Trending shows', SHOWS[:6], 580, '2025')
    else:
        tabs = ''.join(f'<i style="font-style:normal;font-weight:600;font-size:25px;padding:12px 26px;border-radius:40px;background:{b}">{x}</i>' for x, b in [('All 24', '#ca942b55'), ('Movies 14', '#ffffff12'), ('Shows 6', '#ffffff12'), ('People 4', '#ffffff12')])
        right = f'<div class="abs row" style="left:680px;top:143px;gap:14px">{tabs}</div>' + shelf('Movies', FILMS[:6], 235, '2024') + shelf('Shows', ['Starling Bay', 'Star Route', 'Seven Stars', 'Starter Home', 'Lone Star Inn', 'Starlight Pier'], 670, '3 seasons')
    return bar('Search') + left + right


def home(kind):
    data = [('Harbor Nine', 5), ('Cold Lantern', 0), ('The Orchard', 12), ('Saltwater', 0), ('Night Ferry', 1), ('Copper Hills', 23), ('Paper Crown', 0), ('Low Orbit', 3), ('Glass River', 0), ('Northbound', 8)]
    cards = ''
    for i, (n, left) in enumerate(data):
        pill = None if not left else str(left) if kind != 'B' else f'{left} left'
        line = f'{left} episode{"s" if left > 1 else ""} left' if left and kind == 'C' else None
        cards += poster(n, 176, '2025', focus=i == 0, pill=None if kind == 'C' else pill, line=line)
    cw = ''.join(f'<div style="width:360px;flex:none"><div class="p" style="width:360px;height:203px">{art(n + "w", True)}<div class="abs" style="left:0;bottom:0;height:7px;width:{p}%;background:{GOLD}"></div></div>'
                 f'<div class="t" style="margin-top:14px;font-weight:600;font-size:22px">{n}</div><div class="t" style="margin-top:4px;font-size:20px;color:#ffffffa6">{e}</div></div>'
                 for n, e, p in [('Low Orbit', 'S02E05 • Drift', 40), ('Harbor Nine', 'S01E04 • The Buoy', 65), ('Copper Hills', 'S03E01 • Ore', 20), ('Northbound', 'S01E02 • Mile Nine', 80), ('Night Ferry', 'S04E09 • Dock', 55)])
    return f'<div class="abs" style="inset:0;opacity:.5">{art("Harbor Nine hero", True)}</div><div class="abs" style="inset:0;background:linear-gradient(#0009,#0606088c 25%,#060608 62%)"></div>' + bar('Home') + f'''
    <div class="abs" style="left:80px;top:170px;font-weight:800;font-size:76px">Harbor Nine</div><div class="abs" style="left:80px;top:272px;font-size:25px;color:#ffffffd0">2025 · 2 seasons · Drama</div>
    <div class="abs" style="left:80px;top:320px;width:900px;font-size:25px;line-height:1.4;color:#ffffffb8">A harbor pilot takes the night shift and finds a ship that isn't on any list.</div>
    <div class="abs" style="left:80px;top:440px;font-weight:700;font-size:30px">Recently Added Shows</div><div class="abs row" style="left:80px;top:490px;gap:20px">{cards}</div>
    <div class="abs" style="left:80px;top:865px;font-weight:700;font-size:30px">Continue Watching</div><div class="abs row" style="left:80px;top:912px;gap:20px">{cw}</div>'''


def episodes():
    eps = [('S02E01 · Low Tide', 'Sep 24, 2025 · 43m · ★ 8.1', 'w'), ('S02E02 · The Second Buoy', 'Oct 1 · 44m', 'n'), ('S02E03 · Fog Signal', 'Oct 8, 2025 · 41m · ★ 7.9', ''), ('S02E04 · Harbor Master', 'Oct 15, 2025 · 45m · ★ 8.3', '')]
    def rail(title, note, w, tf, tl, tw, to, mf, ml, mw, gap, lg, top, tag):
        c = ''
        for n, m, s in eps:
            x = f'<div class="abs" style="right:10px;top:10px;width:30px;height:30px;border-radius:50%;background:{CHECK};color:#000;font-weight:800;font-size:20px;text-align:center;line-height:30px">✓</div>' if s == 'w' else ''
            nx = f'<span style="border:{tag / 9.5:.1f}px solid #fff;border-radius:7px;padding:1px 9px;font-weight:800;font-size:{tag:.1f}px;letter-spacing:1px;margin-right:10px">UP NEXT</span>' if s == 'n' else ''
            c += (f'<div style="width:{w}px;flex:none"><div class="p {"f" if s == "n" else ""}" style="width:{w}px;height:{w * 9 / 16}px;border-radius:16px">{art(n, True)}{x}</div>'
                  f'<div class="t" style="margin-top:{gap}px;font-size:{tf}px;line-height:{tl}px;font-weight:{tw};color:rgba(255,255,255,{1 if s == "n" else to})">{n}</div>'
                  f'<div class="t" style="margin-top:{lg}px;font-size:{mf}px;line-height:{ml}px;font-weight:{mw};color:#ffffffb3">{nx}{m}</div></div>')
        return f'<div class="abs" style="left:80px;top:{top}px;font-weight:700;font-size:32px">{title} <span style="font-weight:400;font-size:25px;color:#ffffffa0;margin-left:14px">{note}</span></div><div class="abs row" style="left:80px;top:{top + 56}px;gap:40px">{c}</div>'
    e = lambda title, note, w, t, m, top: rail(title, note, w, t * U, t * U * 1.25, 600, .78, m * U, m * U * 1.35, 400, 8 * U, 2 * U, top, m * U * 9.5 / 10.5)
    return (e('Today, Standard posters', 'title 21.7, date line 21.7', 361, 13, 13, 14)
            + e('Today, Large posters', 'title 25, date line 23.4', 433, 15, 14, 340)
            + rail('BK', 'title 23, date line 21, and it never changes with poster size', 361, 23, 28, 600, .92, 21, 26, 500, 14, 6, 712, 19))


def sheet(parts, cols):
    w, h = 960, 540
    rows = -(-len(parts) // cols)
    body = ''.join(f'<div style="width:{w}px"><img src="{f}.png" style="width:{w}px;height:{h}px;display:block"><div style="padding:14px 18px 22px;font:600 26px Inter">{t}</div></div>' for f, t in parts)
    return cols * w + 12 * (cols - 1), rows * (h + 70), f'<div style="display:grid;grid-template-columns:repeat({cols},{w}px);gap:0 12px">{body}</div>'


async def main():
    pages = {'search-today': search_today(), 'search-new-typing': search_new(False), 'search-new-empty': search_new(True),
             'left-today': home('A'), 'left-B': home('B'), 'left-C': home('C'), 'episode-text': episodes()}
    sheets = {'search-side-by-side': sheet([('search-today', 'Today: the keyboard covers the results'), ('search-new-typing', 'New, while typing: results stay in view'), ('search-new-empty', 'New, nothing typed yet')], 2),
              'episodes-left-side-by-side': sheet([('left-today', 'A  Today: a number on shows you have started'), ('left-B', 'B  Number and "left"'), ('left-C', 'C  A line under the title')], 2)}
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path='/usr/bin/google-chrome', args=['--allow-file-access-from-files'])
        async def shot(name, html, w=1920, h=1080):
            f = out / f'{name}.html'
            f.write_text(f'<meta charset="utf-8"><style>{CSS}body{{width:{w}px;height:{h}px{";background:#1c1c1c" if "side" in name else ""}}}</style>{html}')
            page = await b.new_page(viewport={'width': w, 'height': h})
            await page.goto(f.as_uri()); await page.evaluate('document.fonts.ready')
            await page.screenshot(path=out / f'{name}.png'); await page.close(); f.unlink()
        for n, h in pages.items(): await shot(n, h)
        for n, (w, h, html) in sheets.items(): await shot(n, html, w, h)
        await b.close()

asyncio.run(main())
