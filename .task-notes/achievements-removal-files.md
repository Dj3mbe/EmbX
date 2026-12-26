# Achievements removal (Dec 23, owner's go)

Emby has no Achievement Badges plugin (`supportsAchievements` was always false), so
none of this could open. To bring a file back: `git checkout <removal commit>~1 -- <file>`.

## Deleted (11 files, 11,093 lines)
| Lines | File |
|---|---|
| 2683 | lib/ui/screens/settings/achievements_screen.dart |
| 1462 | lib/ui/screens/settings/achievements_chat.dart (part of the screen) |
| 1113 | lib/ui/screens/settings/achievements_friends.dart (part of the screen) |
| 1304 | lib/data/services/achievements_service.dart |
| 1373 | lib/data/models/achievement_models.dart |
| 179 | lib/util/achievement_icons.dart |
| 47 | lib/ui/widgets/friends_nav_slot.dart (Friends button, needs the service) |
| 699 | test/ui/screens/settings/achievements_panel_test.dart |
| 485 | test/ui/screens/settings/friends_panel_test.dart |
| 815 | test/data/services/achievements_service_test.dart |
| 933 | test/support/achievement_plugin_fake.dart |

## Edited (uses removed, nothing else changed)
- lib/app.dart: chat and badge-unlock banners.
- lib/auth/repositories/session_repository.dart: reset on sign-out/switch (2) and the
  plugin probe after sign-in (one request fewer at sign-in).
- lib/di/modules/app_module.dart: service registration.
- lib/ui/widgets/top_toolbar.dart, left_sidebar.dart, bottom_nav/bottom_nav_controller.dart,
  bottom_nav/bottom_navbar_hub_sheet.dart, setup/setup_wizard_previews.dart: Friends button.
- lib/ui/screens/settings/settings_side_panel.dart, panel/services_screen.dart,
  panel/navigation_category_screen.dart, panel/settings_search_index.dart: Integrations
  entry, Friends button switch, search entries. Integrations now lists Calendar and
  Notifications only (phone/desktop; TV Settings never had it).
- lib/preference/user_preferences.dart: showFriendsButton, muteChatBannersDuringPlayback.
- lib/data/services/synced_fields.dart + test/data/synced_fields_test.dart: showFriendsButton.
- lib/ui/widgets/settings/settings_preview_scope.dart: Friends button preview scene.
- packages/server_core feature_detector.dart + its test: supportsAchievements.

## Kept (shared with other code)
unread_badge, relative_time_label, image_mime, sliding_pill_tabs, custom_tv_text_field,
file_picker, material_symbols_icons. Avatars and the avatar menu never used Achievements.

## Left for later
- emoji_picker_flutter in pubspec.yaml: nothing imports it now. Removing it changes
  pubspec.lock, so it goes with the unused-packages job (Cleanup Round 2, item 4).
- Achievement/friends/chat texts in the 68 .arb files: unused now, no APK gain.
