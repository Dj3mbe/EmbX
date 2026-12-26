# Job 3: BK and EmbX compared, on TV (Dec 23, report only, no code changed)

BK = Dj3mbe/silo-android custom a53902e (read only), EmbX = lab 6467d92. Read from the code on both
sides; "proven" = both sides read, "guess" = one side or behaviour not read. Left out: everything in
STATUS.md Decisions/Owner's answers, and Silo-only features (profiles, watch party, AI translate,
requests, Silo realtime, Trending calendar filter, subtitle sync to audio, Silo reset rows).
Areas in your current Lab test (library browse, search, show page episode cards) wait for that test.
Model: Haiku = text/value tweak, Sonnet = clear-plan feature, Opus = redesign or hard.

## Home
| # | What differs | Size | Model | |
|---|---|---|---|---|
| H1 | Pressing Home while on Home: BK jumps to the top, reloads nothing. EmbX reloads every row and the library list (top_toolbar.dart:1519 -> home_view_model refresh), i.e. the 9.79 s again | small | Sonnet | proven |
| H2 | Spoiler settings: EmbX has them but only the show page reads them. Home hero shows unwatched episode descriptions, Next Up stills never blurred (info_area.dart:564) | small | Sonnet | proven |
| H3 | BK's timed announcement pill under the clock (TvBkAnnouncementPill.kt); EmbX has only What's new | small | Sonnet | proven |
| H4 | Continue Watching title has BK's play-circle icon before it; EmbX none | small | Haiku | proven |
| H5 | BK tints the page with a colour from the focused backdrop; EmbX doesn't. Costs work on every move, low value on Fire Sticks: not recommended | medium | Sonnet | proven |

## Library (in Lab test, waits)
| L1 | BK has Recommended, Recently Added, Genres and A-Z pages per library; EmbX opens the grid only (library_suggestions_screen.dart is an empty placeholder). Emby has Latest, Resume, Recommendations, Genres | large | Opus | proven |
| L2 | BK has a Shuffle pill beside Sort and Filter; EmbX only in the top bar | small | Sonnet | proven |
| L3 | A-Z: BK a right-edge rail that grows on focus, only when sorted by Title, filters to the letter; EmbX a bar under the pills, behind a setting, jumps | medium | Sonnet | proven |
| L4 | Empty grid: BK "library is empty" / "no titles match filters" + Clear filters; EmbX "No items found" | small | Sonnet | proven |
| L5 | Collection cards: BK caption "3 / 8 watched" (else years, else "8 films"); EmbX none | small | Sonnet | proven (Emby count field a guess) |
| L6 | Pill labels hard-coded English in EmbX ("Sort", "Filter", "Clear filters") | small | Haiku | proven |

## Search (in Lab test, waits)
| S1 | BK: People row ABOVE titles; EmbX: last | small | Sonnet | proven |
| S2 | BK loads 40 and keeps loading as you scroll; EmbX stops at 24 per type | small | Sonnet | proven |
| S3 | BK shows recent searches as chips on the empty screen with Clear all; EmbX blank, no way to clear | small | Sonnet | proven |
| S4 | Errors: BK message + Try again; EmbX red text only | small | Haiku | proven |
| S5 | Layout: BK one poster grid with All/Movies/Series chips + "N results"; EmbX tabs and one row per type | medium | Sonnet | proven |

## Show and movie page
| D1 | Show page: EmbX header always shows the next episode's name and summary, so the show's own synopsis never appears (minimalist_detail_content.dart:440). BK opens on the show synopsis, switches when you pick an episode, More > Show Series Info | medium | Sonnet | proven |
| D2 | Long synopsis: BK focusable, Select opens the full text; EmbX 3 fixed lines | small | Sonnet | proven |
| D3 | Movie in a collection: BK a row named after the collection, all films in release order, this one marked, "Explore all" card; EmbX only posters under "Also in" | medium | Sonnet | proven |
| D4 | Movie section order: BK Cast, Trailers, collection row, Also in, Related, Details; EmbX Cast, Also in, Trailers, Recommended, Details | small | Haiku | proven |
| D5 | Details table: BK has Director and Writer rows, max 700 dp wide, focusable; EmbX none of these | small | Sonnet | proven |
| D6 | Section titles hard-coded English ("Cast & Crew", "Also in", "Details", "Newest First"...); "Recommended Movies" where BK says "Related Movies" | small | Haiku | proven |
| D7 | BK's season picker lists seasons the server doesn't have; EmbX only missing episodes (episode area, waits) | medium | Sonnet | proven |
| D8 | Person page: no "Filmography · N titles" title; facts as one text line, not BK's pills; bio 2-4 lines vs BK 7 | small | Haiku/Sonnet | proven |

## Collections
| C1 | BK opens a franchise as a box-set page: hero, "8 films · 2001-2011 · 3 of 8 watched", overview, Play/Continue the next unwatched film, films on one row. EmbX opens every collection as the library grid. Emby can do it | medium-large | Opus | proven |
| C2 | "See all" on a Home collection row opens a different page (films behind a Movies pop-up) than a collection card elsewhere (grid) | medium, with C1 | Sonnet | proven |

## Player
| P1 | Up Next: BK full screen, video shrinks left, Play Now with ring, Pick Another, Keep Watching, Exit, Auto-play switch, On Deck row of 12 (Resume + Next Up). EmbX a small Moonfin corner card | large | Opus | proven |
| P2 | Still Watching: BK reuses that screen without countdown; EmbX a Moonfin dialog | with P1 | Opus | proven |
| P3 | HDR passthrough and Dolby Vision on/off in the player's Video menu (DV off plays the HDR10 base; P5 stays DV). EmbX has none. Matters for your hybrid DV/HDR10 files | medium | Opus | proven |
| P4 | Left/Right taps: BK shows a "+30s" chip (taps add up) and the landing time; EmbX jumps silently | small-medium | Sonnet | proven |
| P5 | Hold Left/Right with controls hidden: BK keeps them hidden, chip at top with speed and trickplay frame; EmbX opens the full controls. Speeds identical | medium | Sonnet | proven |
| P6 | Auto-skipped intro: BK "Intro skipped · Watch Intro" undo; EmbX nothing. Skip pill: BK's fills as its timer runs; EmbX Moonfin capsule + close chip | medium | Sonnet | proven |
| P7 | Chapters and Stats open as pop-ups; BK opens them in the menu's place, Back returns to the row | small-medium | Sonnet | proven / Stats guess |
| P8 | Subtitle Timing has no "Reset timing" row; subtitle Appearance has no Font row | small | Haiku/Sonnet | proven |

## Settings
| T1 | Playback > Advanced: BK one page of 8 rows; EmbX 5 old Moonfin sub-pages (already yours to decide in Next) | medium | Sonnet | proven |
| T2 | HDR on/off, Dolby Vision on/off rows (same work as P3) | medium | Opus | proven |
| T3 | Force HDR Passthrough, True Black Bars rows missing | small-medium | Sonnet | guess (BK's player side not read) |

## Calendar (EmbX is still Moonfin's agenda list on TV)
| K1 | BK: week strip (arrows, 7 day cells with dots, Today, month), each day a heading over a row of posters, empty days say "Nothing scheduled", badges on the poster. EmbX: tabs over one long text list with a preview panel; no tvPx sizes in any calendar file | large | Opus | proven |

## Top 10, in order (value to a viewer, then cost)
1. H1 Home on Home: jump to top, no reload. Small, Sonnet. Also stops repeat 9.79 s loads.
2. P1+P2 BK Up Next screen with On Deck, Still Watching folded in. Large, Opus, lots of usage.
3. D1 Show page opens on the show's synopsis, Show Series Info. Medium, Sonnet.
4. P3+T2 HDR and Dolby Vision on/off (player menu + Settings). Medium, Opus.
5. P4+P5 "+30s" chip and hidden-controls scan chip. Medium, Sonnet.
6. P6 Intro skipped / Watch Intro undo and BK's filling skip pill. Medium, Sonnet.
7. D3+D4 Collection row on movie pages, BK section order. Medium, Sonnet.
8. S1-S4 Search bundle, after your Lab test. Small, Sonnet.
9. C1+C2 Box-set page with Play next unwatched. Medium-large, Opus.
10. K1 Calendar as BK's week view. Large, Opus, lots of usage.
Cheap add-ons for any round: H2, H4, D2, D5, D8, L4, and the English-only labels (L6, D6, Haiku),
which break "keep all languages".
