/// The quality choices in the player and on a long press of Play. Emby takes
/// only a bitrate cap in Mbps and sizes the picture to fit, so the
/// resolution names what the cap is expected to give.
const qualityCaps = <(String, int)>[
  ('1080p', 20),
  ('1080p', 10),
  ('1080p', 8),
  ('1080p', 6),
  ('720p', 4),
  ('720p', 3),
  ('720p', 2),
  ('480p', 1),
];
