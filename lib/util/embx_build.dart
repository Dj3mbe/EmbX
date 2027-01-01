/// Whether this is an EmbX Lab build, from the EMBX_CHANNEL build define.
/// Lab builds show timings that help find what's slow.
const bool isEmbxLab = String.fromEnvironment('EMBX_CHANNEL') == 'lab';

/// Whether the TV player's new controls can be used. Lab builds offer them, and
/// the release keeps the ones it has. Not a constant, so tests can turn it on.
bool offersNewTvControls = isEmbxLab;
