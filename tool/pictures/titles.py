"""Made-up titles for the picture rig. Nothing here is a real film, show or person."""

# id, name, year, scene, palette, font, rating, minutes, genres, overview
MOVIES = [
    (101, 'The Salt Road', 2025, 'desert', 'noon', 'Archivo', 'PG-13', 128, ['Adventure', 'Drama'],
     'A retired map maker crosses a white desert with a girl who claims to know where the last well is. The road they follow has not been on any map for ninety years.'),
    (102, 'Paper Moons', 2024, 'hills', 'dusk', 'Literata', 'PG', 101, ['Romance', 'Drama'],
     'Two lantern makers in rival villages write to each other for a year without knowing who the other is.'),
    (103, 'Glass Harbour', 2025, 'city', 'teal', 'Inter', 'R', 117, ['Thriller', 'Crime'],
     'A night-shift crane driver sees a ship arrive that nobody has booked, and becomes the only witness to what is unloaded.'),
    (104, 'Last Train to Orrin', 2023, 'snow', 'ice', 'Archivo', 'PG-13', 109, ['Mystery', 'Drama'],
     'Snow stops the last train one valley short of home. By morning one passenger too many is on board.'),
    (105, 'Ember Falls', 2024, 'peaks', 'fire', 'Rajdhani', 'R', 134, ['Action', 'Science Fiction'],
     'When the mountain wakes, a crew of volunteer pilots has one night to empty the valley below it.'),
    (106, 'Quiet Orbit', 2025, 'space', 'violet', 'Orbitron', 'PG-13', 122, ['Science Fiction'],
     'Alone on a relay station for eleven months, an engineer starts getting answers to messages she has not sent yet.'),
    (107, "The Beekeeper's Map", 2022, 'hills', 'gold', 'Literata', 'PG', 97, ['Family', 'Adventure'],
     'Three cousins follow a map drawn by bees across their grandfather\'s island.'),
    (108, 'Tidewrack', 2023, 'sea', 'storm', 'Inter', 'R', 113, ['Horror', 'Mystery'],
     'Every spring tide leaves something new on the beach. This year it leaves a door.'),
    (109, 'Winter Static', 2024, 'snow', 'night', 'Rajdhani', 'PG-13', 105, ['Thriller'],
     'A radio operator in the far north hears a town that burned down in 1961.'),
    (110, 'Copper and Rain', 2021, 'city', 'amber', 'Archivo', 'PG-13', 119, ['Crime', 'Drama'],
     'A locksmith returns to the city that forgot him, to open one last door.'),
    (111, 'The Understudy Sky', 2025, 'sea', 'pink', 'Literata', 'PG', 111, ['Comedy', 'Drama'],
     'A theatre company loses its lead, its roof and its nerve on the same night.'),
    (112, 'Nine Lanterns', 2020, 'peaks', 'dusk', 'Inter', 'PG-13', 126, ['Fantasy', 'Adventure'],
     'Nine lights guard the pass. Eight have gone out.'),
]

SHOWS = [
    (201, 'Harbour Nine', 2023, 'sea', 'teal', 'Inter', 'TV-MA', 52, ['Drama', 'Crime'],
     'The rescue crew of a remote lighthouse station answers calls no one else will, and starts to see a pattern in them.'),
    (202, 'The Long Fields', 2024, 'hills', 'noon', 'Literata', 'TV-14', 46, ['Drama'],
     'Four sisters inherit a farm, its debts and a neighbour who has been waiting thirty years.'),
    (203, 'Station Kestrel', 2025, 'space', 'ice', 'Orbitron', 'TV-14', 58, ['Science Fiction'],
     'The smallest station in the system is the only one still answering.'),
    (204, 'Foxglove Lane', 2022, 'city', 'dusk', 'Archivo', 'TV-MA', 44, ['Mystery', 'Crime'],
     'On a street where everyone knows everyone, nobody knows who lives at number nine.'),
    (205, 'Nightferry', 2025, 'sea', 'night', 'Rajdhani', 'TV-MA', 50, ['Thriller', 'Mystery'],
     'The last crossing of the day takes on passengers who never seem to get off.'),
    (206, 'Red Kettle Pass', 2021, 'desert', 'fire', 'Archivo', 'TV-14', 49, ['Western', 'Drama'],
     'A new sheriff, an old map and a town that would rather have neither.'),
]

EPISODES = ['Slack Water', 'The Lamp Room', 'A Call from the North', 'Fog Signal', 'What the Tide Kept',
            'The Second Boat', 'No Reply', 'Landfall']

PEOPLE = [(301, 'Mara Ellison', 'Actor'), (302, 'Tobias Renn', 'Actor'), (303, 'Ines Okafor-Hale', 'Actor'),
          (304, 'Jonah Vask', 'Actor'), (305, 'Lena Marchetti', 'Actor'), (306, 'Sam Whitlock', 'Actor'),
          (307, 'Priya Anand', 'Director')]

COLLECTIONS = [(7374196, 'IMDB Top 250 Movies', [101, 103, 105, 106, 104, 110, 112, 108]),
               (402, 'The Lantern Films', [102, 112, 107]),
               (403, 'Storm Season', [108, 105, 109, 104])]

# A page the TV and the phone draw with the same code.
PLAYLISTS = [(501, 'Rainy Sunday', [111, 102, 104, 107])]

# One of each kind has a text no page can show whole
LONG = {'104', '205', '305', '403'}
LONG_TEXT = ('It begins with a letter that was posted forty years ago and arrives on the wrong morning. Nobody in the valley remembers writing it, '
             'though everyone knows the hand, and by noon the whole village has an opinion on who should answer. What follows is a slow and careful story '
             'about the people who stayed, the ones who left without saying why, and the road that still joins them when the snow allows it. '
             'Along the way there is a wedding that nearly happens twice, a dog with a better memory than its owner, and a bridge that three '
             'generations have promised to repair. When the thaw finally comes, it brings back more than anyone had asked for, and each of them has '
             'to decide how much of the truth a small place can hold before it stops feeling like home.')
