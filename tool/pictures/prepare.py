"""Adds the picture driver to a copy of the app. $1: the copy, never the real tree."""
import pathlib, shutil, sys
app, here = pathlib.Path(sys.argv[1]), pathlib.Path(__file__).parent


def edit(path, *changes):
    file = app / path; text = file.read_text()
    for old, new in changes:
        if text.count(old) != 1: sys.exit(f'{path}: expected once, found {text.count(old)} times: {old!r}')
        text = text.replace(old, new)
    file.write_text(text)


(app / 'lib/shots').mkdir()
shutil.copy(here / 'app/shots_driver.dart', app / 'lib/shots')
edit('lib/main.dart',
     ("import 'dart:async';\n", "import 'dart:async';\nimport 'shots/shots_driver.dart';\n"),
     ('  ScrollSensitivityBinding.ensureInitialized();\n', '  ScrollSensitivityBinding.ensureInitialized();\n  await shotsSeed();\n'),
     ('  await configureDependencies();\n  _installCrashHandlers();\n', '  await configureDependencies();\n  await shotsSignIn();\n  _installCrashHandlers();\n'),
     ('  runApp(const EmbxApp());\n', '  runApp(const EmbxApp());\n  shotsListen();\n'))
logos = 'lib/ui/widgets/hero_logos.dart'
# Older code to compare with may not have it
if (app / logos).exists() and '_findUrl' in (app / logos).read_text():
    known, find = '  static String? _knownUrl(AggregatedItem item) {\n', '    UserPreferences prefs,\n  ) async {\n    final art ='
    edit(logos,
         ("import '../../util/platform_detection.dart';\n", "import '../../util/platform_detection.dart';\nimport '../../shots/shots_driver.dart';\n"),
         ('      prefs.effectiveTmdbApiKey.isNotEmpty &&\n', ''),
         (known, known + '    return shotsLogo(item);\n'),
         (find, find.replace('    final art =', '    return shotsLogo(item);\n    final art =')))
build = 'lib/util/embx_build.dart'
if 'offersNewTvControls' in (app / build).read_text():
    edit(build, ('bool offersNewTvControls = isEmbxLab;', 'bool offersNewTvControls = true;'))
edit('lib/data/services/error_report_sender.dart', ('https://embx-reports.dddrumzzz.workers.dev', 'http://10.0.2.2:8096/none'))
edit('android/app/build.gradle.kts',
     ('listOf("arm64-v8a", "armeabi-v7a")', 'listOf("x86_64")'),
     ('                "lib/armeabi-v7a/libc++_shared.so",\n', '                "lib/armeabi-v7a/libc++_shared.so",\n                "lib/x86_64/libc++_shared.so",\n'),
     ('            excludes += setOf("lib/x86_64/**")\n', ''))
