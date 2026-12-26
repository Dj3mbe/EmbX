import 'package:flutter/material.dart';

/// Shows why the server ended playback. The snack bar stays up on the
/// screen the player closes to.
void showPlaybackEndedByServer(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message)),
  );
}
