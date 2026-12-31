part of '../settings_side_panel.dart';

/// The help cards on the Advanced pages, worded as the owner approved them.
abstract final class _AdvancedHelp {
  static const frameRate = EmbxHelp(
    does: 'Switches your TV to match the video’s frame rate. Scale on TV can also change the resolution; Scale on Device changes only the refresh rate.',
    when: 'Leave it on for smooth motion. Try Scale on Device or Disabled if the screen stays black too long when a video starts.',
    fallback: 'Scale on TV',
  );
  static const profile7Hdr10 = EmbxHelp(
    does: 'Plays Dolby Vision profile 7 as plain HDR10 instead of converting it to profile 8. No effect if your device plays profile 7 itself.',
    when: 'Colours or picture look wrong on some Dolby Vision films.',
    fallback: 'Off',
  );
  static const hevcLevel = EmbxHelp(
    does: 'Lets files marked above your TV’s HEVC level play directly instead of being converted.',
    when: 'Raise it if a HEVC file gets converted for its level. Go back to Auto if it stutters.',
    fallback: 'Auto',
  );
  static const profile7DirectPlay = EmbxHelp(
    does: 'Chooses whether profile 7 files play directly or the server converts them.',
    when: 'Leave on Auto. Try Enabled if a film is converted when it shouldn’t be.',
    fallback: 'Auto',
  );
  static const dolbyFallback = EmbxHelp(
    does: 'On a TV without Dolby Vision, plays the HDR10 picture and either shows a small notice or says nothing.',
    when: 'Choose Play quietly if the notice bothers you.',
    fallback: 'Show a notice',
  );
  static const stripHdr10Plus = EmbxHelp(
    does: 'Drops the Dolby Vision layer from files that also have HDR10+.',
    when: 'Those files show a broken picture or won’t play.',
    fallback: 'Off',
  );
  static const bufferAhead = EmbxHelp(
    does: 'Sets how far ahead a video loads while playing. Uses more storage. Doesn’t affect converted videos.',
    when: 'Raise it if playback pauses to buffer on a weak connection.',
    fallback: 'Default',
  );
  static const softwareDecoders = EmbxHelp(
    does: 'Uses the app’s own audio and AV1 decoders before the TV’s.',
    when: 'A file has no sound or won’t play. Turn it off if passthrough stops working.',
    fallback: 'Off on TV',
  );
  static const redetectDisplay = EmbxHelp(
    does: 'Checks again which HDR formats your TV supports.',
    when: 'After changing TVs, receivers or HDMI settings.',
    fallback: 'Action, no setting',
  );
  static const notHdr = EmbxHelp(
    does: 'Tells EmbX to treat the screen as SDR.',
    when: 'HDR video looks washed out or dim on a non-HDR TV.',
    fallback: 'Off',
  );
  static const autoHdr = EmbxHelp(
    does: 'Turns on HDR in Windows when an HDR video starts, and off again when it ends. The screen goes black for a moment each time.',
    when: 'You keep HDR off in Windows but want it for films. With HDR on in Windows, films use it by themselves.',
    fallback: 'Disabled',
  );
  static const pcPassthrough = EmbxHelp(
    does: 'Sends surround sound untouched over HDMI to your soundbar or receiver. Manual lets you pick formats. The volume is then set on the receiver. Night Mode turns passthrough off.',
    when: 'Your receiver plays these formats itself. Disable it if you get silence or noise.',
    fallback: 'Disabled',
  );
  static const passthrough = EmbxHelp(
    does: 'Sends surround sound untouched to your soundbar or receiver. Auto follows what’s detected; Manual lets you pick formats. Night Mode turns passthrough off.',
    when: 'Leave on Auto. Disable it if you get silence or noise.',
    fallback: 'Auto',
  );
  static const passthroughOutput = EmbxHelp(
    does: 'Chooses who packages the sound for HDMI: the device (Auto) or EmbX (IEC, all formats or TrueHD only).',
    when: 'Passthrough is silent or drops out on Auto.',
    fallback: 'Auto',
  );
  static const passthroughFormat = EmbxHelp(
    does: 'Sends that one format untouched to your sound system. EAC3 and TrueHD can carry Atmos; DTS-HD can carry DTS:X.',
    when: 'Turn on only the formats your sound system plays.',
    fallback: 'Off',
  );
  static const downmix = EmbxHelp(
    does: 'Mixes surround sound down to two channels.',
    when: 'You use TV speakers or a stereo system and voices are hard to hear.',
    fallback: 'Off',
  );
  static const maxChannels = EmbxHelp(
    does: 'Sets the most channels EmbX accepts. Files with more are converted by the server.',
    when: 'Your sound system can’t handle 7.1 tracks.',
    fallback: 'Auto detect',
  );
  static const delayDecoded = EmbxHelp(
    does: 'Shifts sound timing when the device decodes the audio, from -500 to +500 ms.',
    when: 'Lips and voices don’t match and passthrough isn’t in use.',
    fallback: '0 ms',
  );
  static const delayPassthrough = EmbxHelp(
    does: 'Shifts sound timing when audio is passed through, from -500 to +500 ms.',
    when: 'Lips and voices don’t match on your soundbar or receiver.',
    fallback: '0 ms',
  );
  static const fallbackLanguage = EmbxHelp(
    does: 'Sets a second choice when your main audio language isn’t in the file.',
    when: 'You watch in more than one language.',
    fallback: 'None',
  );
  static const preferDefaultTrack = EmbxHelp(
    does: 'Favours the track the file marks as its default.',
    when: 'EmbX keeps picking a different track than you expect.',
    fallback: 'Off',
  );
  static const preferDescription = EmbxHelp(
    does: 'Picks narrated tracks that describe what’s on screen.',
    when: 'You want scenes described aloud.',
    fallback: 'Off',
  );
  static const fallbackCodec = EmbxHelp(
    does: 'Sets the format the server uses when it has to convert audio.',
    when: 'Converted audio is silent on your system.',
    fallback: 'Auto detect',
  );
  static const transcodeCodecs = EmbxHelp(
    does: 'Makes the server convert the formats you tick. Video is left as it is.',
    when: 'One audio format never plays properly.',
    fallback: 'None',
  );
  static const connection = EmbxHelp(
    does: 'Shows how your sound is connected and how many channels it takes.',
    when: 'Checking that your soundbar or receiver was detected.',
    fallback: 'Information only',
  );
  static const supportedFormats = EmbxHelp(
    does: 'Lists the surround formats your setup reports.',
    when: 'Before turning on formats in Manual.',
    fallback: 'Information only',
  );
  static const redetectAudio = EmbxHelp(
    does: 'Checks your audio setup again and resets passthrough, downmix and channel limit.',
    when: 'After changing audio gear, or when sound settings are a mess.',
    fallback: 'Action, no setting',
  );
  static const zoom = EmbxHelp(
    does: 'Sets how the picture fills the screen: Fit, Auto Crop (fills, trimming edges) or Stretch.',
    when: 'You want to get rid of black bars.',
    fallback: 'Fit',
  );
  static const cropBars = EmbxHelp(
    does: 'Detects black bars in the video and zooms past them.',
    when: 'Films have bars baked into the picture.',
    fallback: 'Off',
  );
  static const recropInterval = EmbxHelp(
    does: 'Sets how often the bars are checked: once, or every 1, 5 or 10 seconds.',
    when: 'A film changes shape partway, like IMAX scenes.',
    fallback: 'Once',
  );
  static const pauseDescription = EmbxHelp(
    does: 'Dims the video and shows the description while paused.',
    when: 'You want a reminder of what you’re watching.',
    fallback: 'Off',
  );
  static const hideControls = EmbxHelp(
    does: 'Sets how long player controls stay up: 1, 3 or 5 seconds.',
    when: 'The controls vanish too fast or linger too long.',
    fallback: '5 seconds',
  );
  static const hdrDimming = EmbxHelp(
    does: 'Darkens the player controls during HDR video, up to 70%.',
    when: 'The controls glare on dark HDR scenes.',
    fallback: 'Off',
  );
  static const chapterMarks = EmbxHelp(
    does: 'Shows chapter points on the progress bar.',
    when: 'You like skipping by chapter.',
    fallback: 'Off',
  );
  static const trickPlay = EmbxHelp(
    does: 'Shows preview pictures while you seek: one, a strip or full screen.',
    when: 'Disable it if seeking feels slow.',
    fallback: 'Single',
  );
  static const pauseScrubbing = EmbxHelp(
    does: 'Pauses the video while you seek with previews.',
    when: 'Turn off if you want it to keep playing.',
    fallback: 'On',
  );
  static const tunneling = EmbxHelp(
    does: 'Sends video and audio through a linked hardware path.',
    when: 'Heavy 4K files stutter. Turn it off if picture or sound drops.',
    fallback: 'Off',
  );
  static const externalPlayer = EmbxHelp(
    does: 'Opens videos in another player app.',
    when: 'A file won’t play well in EmbX.',
    fallback: 'Off',
  );
  static const externalPlayerApp = EmbxHelp(
    does: 'Chooses which player app is opened.',
    when: 'You use an external player and want to skip the question.',
    fallback: 'Ask each time',
  );
  static const autoHideSkip = EmbxHelp(
    does: 'Removes the skip button after a few seconds.',
    when: 'The button stays over the picture too long.',
    fallback: '10 seconds',
  );
  static const nextUpDisplay = EmbxHelp(
    does: 'Shows the next episode as a large card, a small one, or not at all.',
    when: 'Choose Minimal to cover less of the screen.',
    fallback: 'Extended',
  );
  static const nextUpTimeout = EmbxHelp(
    does: 'Sets the countdown before the next episode starts, up to 30 seconds. At 0 it waits for you.',
    when: 'You want more or less time to say no.',
    fallback: '7 seconds',
  );
  static const replaceSkipOutro = EmbxHelp(
    does: 'Shows the next episode card when the credits start, instead of a skip button.',
    when: 'You want to move on as soon as credits roll.',
    fallback: 'Off',
  );
  static const nextAirDate = EmbxHelp(
    does: 'After the latest episode, shows when the next one airs.',
    when: 'You follow shows that are still airing.',
    fallback: 'On',
  );
  static const preferSdh = EmbxHelp(
    does: 'Favours subtitles that also describe sounds and speakers.',
    when: 'You’re hard of hearing or watch muted.',
    fallback: 'Off',
  );
  static const preferText = EmbxHelp(
    does: 'Favours text subtitles over picture-based ones.',
    when: 'You want your own font and size to apply.',
    fallback: 'Off',
  );
  static const preferExternal = EmbxHelp(
    does: 'Favours separate subtitle files over ones inside the video.',
    when: 'Your downloaded subtitles are better than the built-in ones.',
    fallback: 'Off',
  );
  static const rewindSubtitles = EmbxHelp(
    does: 'With subtitles off, a rewind of 30 seconds or less shows them until you catch up.',
    when: 'You often rewind to catch a line.',
    fallback: 'Off',
  );
  static const embeddedStyles = EmbxHelp(
    does: 'Keeps the colours and styling stored in the subtitle track.',
    when: 'Turn off to force your own look.',
    fallback: 'On',
  );
  static const embeddedSizes = EmbxHelp(
    does: 'Keeps the text sizes stored in the subtitle track.',
    when: 'Turn off if some subtitles are tiny or huge.',
    fallback: 'On',
  );
  static const pgs = EmbxHelp(
    does: 'Lets the player draw PGS picture subtitles itself, without the server converting.',
    when: 'Leave on. Turn off only if they fail to show.',
    fallback: 'On',
  );
  static const ass = EmbxHelp(
    does: 'Lets the player draw ASS and SSA subtitles itself.',
    when: 'Leave on. Turn off only if they look broken.',
    fallback: 'On',
  );
}
