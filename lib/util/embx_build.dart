/// Whether this is an EmbX Lab build, from the EMBX_CHANNEL build define.
/// Lab builds show timings that help find what's slow.
const bool isEmbxLab = String.fromEnvironment('EMBX_CHANNEL') == 'lab';
