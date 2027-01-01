import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:server_core/server_core.dart';

import '../../../data/models/aggregated_item.dart';
import '../../../data/models/calendar_episode.dart';
import '../../../data/services/episode_calendar.dart';
import '../../../data/services/library_scope_service.dart';
import '../../../data/viewmodels/item_detail_view_model.dart';
import '../../../l10n/app_localizations.dart';
import '../../../preference/preference_constants.dart';
import '../../../preference/user_preferences.dart';
import '../../navigation/destinations.dart';

/// What the TV's and the phone's Calendar share.

/// The signed-in account's calendar of [list].
EpisodeCalendar calendarOf(CalendarList list) => EpisodeCalendar.of(
  GetIt.instance<MediaServerClient>(),
  GetIt.instance<LibraryScopeService>(),
  list,
);

String calendarListLabel(AppLocalizations l10n, CalendarList list) =>
    switch (list) {
      CalendarList.following => l10n.calendarFollowing,
      CalendarList.trending => l10n.trending,
    };

/// What stands in for a week of [calendar] with no shows.
({String title, String? body}) calendarEmptyText(
  AppLocalizations l10n,
  EpisodeCalendar calendar,
) => switch (calendar.list) {
  CalendarList.trending => (title: l10n.calendarNothingTrending, body: null),
  CalendarList.following when calendar.hasNoShows => (
    title: l10n.calendarFollowsNothing,
    body: l10n.calendarFollowsNothingHint,
  ),
  CalendarList.following => (title: l10n.calendarNothingThisWeek, body: null),
};

/// The first day of the week holding [day].
DateTime calendarWeekOf(
  BuildContext context,
  UserPreferences prefs,
  DateTime day,
) {
  final first = switch (prefs.get(UserPreferences.calendarWeekStart)) {
    CalendarWeekStart.sunday => DateTime.sunday,
    CalendarWeekStart.monday => DateTime.monday,
    // Material counts Sunday as 0, DateTime as 7.
    CalendarWeekStart.locale =>
      switch (MaterialLocalizations.of(context).firstDayOfWeekIndex) {
        0 => DateTime.sunday,
        final day => day,
      },
  };
  return day.subtract(Duration(days: (day.weekday - first + 7) % 7));
}

/// Opens [card]'s show on its episode.
void openCalendarCard(
  BuildContext context,
  EpisodeCalendar calendar,
  CalendarCard card,
) {
  final CalendarCard(:show, :episode) = card;
  final seriesId = show.seriesId;
  ItemDetailViewModel.openShowAt(
    seriesId,
    season: episode.season,
    number: episode.number,
  );
  context.push(
    Destinations.item(seriesId, serverId: calendar.serverId),
    extra: AggregatedItem(
      id: seriesId,
      serverId: calendar.serverId,
      rawData: {
        'Id': seriesId,
        'Name': show.name,
        'Type': 'Series',
        'ProviderIds': {'Tmdb': show.tmdbId},
      },
    ),
  );
}

/// [show]'s poster, [width] pixels wide or the next size up.
String calendarPosterUrl(CalendarShow show, int width) {
  if (show.poster case final path?) {
    // TMDB's own sizes.
    return 'https://image.tmdb.org/t/p/${width > 342 ? 'w500' : 'w342'}$path';
  }
  return GetIt.instance<MediaServerClient>().imageApi.getPrimaryImageUrl(
    show.seriesId,
    maxWidth: width,
  );
}

String? calendarPremiereLabel(
  AppLocalizations l10n,
  CalendarPremiere? premiere,
) => switch (premiere) {
  CalendarPremiere.series => l10n.premiere,
  CalendarPremiere.season => l10n.calendarBadgeSeasonPremiere,
  null => null,
};
