import 'package:flutter/foundation.dart';

/// The last thing the app started or finished that has frozen it before. It
/// travels with the route in Android's exit record, so a freeze names the
/// step it happened in.
final lastStep = ValueNotifier<String>('');

void markStep(String step) => lastStep.value = step;
