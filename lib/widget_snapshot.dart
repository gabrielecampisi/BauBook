import 'appearance.dart';
import 'l10n.dart';
import 'models.dart';
import 'utils.dart';

/// Only a bounded projection is written to the device's widget store.
/// No owner details, medical notes, paths, credentials or entire pet records.
class WidgetSnapshot {
  static const actions = {
    'deadlines',
    'therapy',
    'animals',
    'weight',
    'meal',
    'expense',
    'note',
    'settings',
    'event',
    'newTherapy',
    'newAnimal',
    'assistant',
    'events',
    'therapyDetail',
    'deadlineDetail',
  };

  static Map<String, dynamic> build({
    required bool enabled,
    required List<Dog> animals,
    required BauPalette palette,
    required bool details,
    required String? selectedId,
    required DateTime now,
    Map<String, String> photos = const {},
  }) {
    final labels = {
      'locked': l10n.plusAccessRequired,
      'refresh': l10n.widgetRefresh,
      'privacy': l10n.widgetPrivacyHidden,
      'empty': l10n.widgetEmpty,
      'deadlines': l10n.widgetDeadlines,
      'therapy': l10n.widgetTherapy,
      'animals': l10n.widgetAnimals,
      'quick': l10n.widgetQuick,
      'stats': l10n.widgetStats,
      'muffin': l10n.widgetMuffin,
      'event': l10n.widgetEvent,
      'newTherapy': l10n.widgetNewTherapy,
      'logWeight': l10n.widgetLogWeight,
      'all': l10n.widgetAll,
      'petsCount': l10n.widgetPetsCount,
      'activeCount': l10n.widgetActiveCount,
      'dueCount': l10n.widgetDueCount,
      'eventsCount': l10n.widgetEventsCount,
      'noDeadlines': l10n.widgetNoDeadlines,
      'noTherapies': l10n.widgetNoTherapies,
      'late': l10n.widgetLate,
      'planned': l10n.widgetPlanned,
      'completed': l10n.widgetCompleted,
      'scheduled': l10n.widgetScheduled,
      'newAnimal': l10n.msgAggiungiAnimale,
      'assistant': l10n.msgAssistente,
      'goTherapy': l10n.widgetGoTherapy,
      'goDeadlines': l10n.widgetGoDeadlines,
      'check': l10n.widgetCheck,
      'muffinWelcome': l10n.widgetMuffinWelcome,
      'muffinOk': l10n.widgetMuffinOk,
      'muffinLate': l10n.widgetMuffinLate,
      'muffinOverdue': l10n.widgetMuffinOverdue,
      'muffinTherapy': l10n.widgetMuffinTherapy,
      'muffinDue': l10n.widgetMuffinDue,

      'weight': l10n.msgPeso,
      'meal': l10n.journalAddMeal,
      'expense': l10n.msgSpese,
      'note': l10n.journalAddNote,
    };
    final scope = animals
        .where((d) => selectedId == null || d.id == selectedId)
        .toList();
    final day = DateTime(now.year, now.month, now.day);
    final end = day.add(const Duration(days: 7));
    final result = <String, dynamic>{
      'enabled': enabled,
      'expires': end.millisecondsSinceEpoch,
      'day': Entry.dayKey(day),
      'labels': labels,
      'colors': {
        'original': palette.original,
        'background': palette.background.toARGB32(),
        'panel': palette.panel.toARGB32(),
        'ink': palette.backgroundInk.toARGB32(),
        'panelInk': palette.panelInk.toARGB32(),
        'secondaryPanel': palette.secondaryPanel.toARGB32(),
        'secondaryInk': palette.secondaryInk.toARGB32(),
        'accentEnd': palette.accentEnd.toARGB32(),
        'radius': palette.radius.round(),
        'accent': palette.accent.toARGB32(),
        'accentInk': palette.accentInk.toARGB32(),
      },
    };
    if (!enabled) return result;
    if (details) result['photos'] = photos;
    Map<String, dynamic> row(
      String title,
      String subtitle, {
      String? id,
      String? photo,
    }) => {'title': title, 'subtitle': subtitle, 'id': ?id, 'photo': ?photo};
    final deadlines = <({Dog dog, Entry entry})>[];
    for (final dog in scope) {
      for (final entry in [...dog.overdue, ...dog.upcoming]) {
        if (!entry.renewed && entry.nextDate != null) {
          deadlines.add((dog: dog, entry: entry));
        }
      }
    }
    deadlines.sort((a, b) => a.entry.nextDate!.compareTo(b.entry.nextDate!));
    final todayDeadlines = deadlines.where(
      (r) => calendarDaysBetween(day, r.entry.nextDate!) <= 30,
    );
    final dueRows = <Map<String, dynamic>>[
      if (details)
        for (final item in todayDeadlines)
          {
            ...row(
              '${item.dog.displayName} · ${item.entry.displayTitle}',
              fmtDate(item.entry.nextDate!),
              id: item.dog.id,
            ),
            'name': item.dog.displayName,
            'cat': item.dog.isCat,
            'description': item.entry.displayTitle,
            'entryId': item.entry.id,
            'badge': fmtDate(item.entry.nextDate!),
            'dueDay': Entry.dayKey(item.entry.nextDate!),
            'days': calendarDaysBetween(day, item.entry.nextDate!),
            'relative': calendarDaysBetween(day, item.entry.nextDate!) < 0
                ? l10n.overdueDays(
                    -calendarDaysBetween(day, item.entry.nextDate!),
                  )
                : l10n.dueInDays(
                    calendarDaysBetween(day, item.entry.nextDate!),
                  ),
          },
    ];
    final therapies = <String, dynamic>{};
    final muffinDays = <String, dynamic>{};
    final statsDays = <String, dynamic>{};
    for (var i = 0; i < 7; i++) {
      final date = DateTime(day.year, day.month, day.day + i);
      final rows = <({int minutes, Map<String, dynamic> data})>[];
      var count = 0, done = 0, active = 0;
      int? earliestPending;
      for (final dog in scope) {
        for (final entry in dog.entries) {
          if (entry.type != EntryType.therapy || entry.renewed) continue;
          final elapsed = calendarDaysBetween(entry.date, date);
          if (elapsed < 0 ||
              (entry.endDate != null &&
                  calendarDaysBetween(date, entry.endDate!) < 0)) {
            continue;
          }
          active++;
          final reminders =
              entry.reminders
                  .where((r) => elapsed % r.everyDays.clamp(1, 3650) == 0)
                  .toList()
                ..sort(
                  (a, b) => (a.hour * 60 + a.minute).compareTo(
                    b.hour * 60 + b.minute,
                  ),
                );
          if (reminders.isEmpty) continue;
          count++;
          final administered = entry.doneOn(date);
          if (administered) {
            done++;
          } else {
            final minute = reminders.first.hour * 60 + reminders.first.minute;
            if (earliestPending == null || minute < earliestPending) {
              earliestPending = minute;
            }
          }
          if (details) {
            final times = reminders
                .map(
                  (r) =>
                      '${r.hour.toString().padLeft(2, '0')}:${r.minute.toString().padLeft(2, '0')}',
                )
                .join(', ');
            rows.add((
              minutes: reminders.first.hour * 60 + reminders.first.minute,
              data: {
                ...row(
                  '${dog.displayName} · ${entry.displayTitle}',
                  '$times · ${administered ? l10n.msgSomministrato : l10n.widgetScheduled}',
                  id: dog.id,
                ),
                'name': dog.displayName,
                'cat': dog.isCat,
                'description': [
                  entry.displayTitle,
                  if (entry.dosage.isNotEmpty) entry.dosage,
                ].join(' · '),
                'entryId': entry.id,
                'badge': times,
                'minutes': reminders.first.hour * 60 + reminders.first.minute,
                'lastMinutes': reminders.last.hour * 60 + reminders.last.minute,
                'done': administered,
              },
            ));
          }
        }
      }
      // Keep one row per therapy (all of its scheduled times), ordered by the
      // first administration of the day, regardless of the animal order.
      rows.sort((a, b) {
        final byDone = (a.data['done'] == true ? 1 : 0).compareTo(
          b.data['done'] == true ? 1 : 0,
        );
        if (byDone != 0) return byDone;
        final byTime = a.minutes.compareTo(b.minutes);
        if (byTime != 0) return byTime;
        return (a.data['title'] as String).compareTo(b.data['title'] as String);
      });
      therapies[Entry.dayKey(date)] = {
        'summary': '$done / $count · ${l10n.widgetTherapyProgress}',
        'done': done,
        'count': count,
        'rows': [for (final item in rows) item.data],
      };
      final overdue = deadlines.any(
        (r) => calendarDaysBetween(date, r.entry.nextDate!) < 0,
      );
      final due = deadlines.where((r) {
        final days = calendarDaysBetween(date, r.entry.nextDate!);
        return days >= 0 && days <= 30;
      }).length;
      final soon = deadlines.any((r) {
        final days = calendarDaysBetween(date, r.entry.nextDate!);
        return days >= 0 && days <= 3;
      });
      final minute = i == 0 ? now.hour * 60 + now.minute : 0;
      final scenario = scope.isEmpty
          ? 'welcome'
          : earliestPending != null && earliestPending < minute
          ? 'late'
          : overdue
          ? 'overdue'
          : count > done
          ? 'therapy'
          : soon
          ? 'due'
          : 'ok';
      muffinDays[Entry.dayKey(date)] = {
        'scenario': scenario,
        'pending': earliestPending,
        'overdue': overdue,
      };
      statsDays[Entry.dayKey(date)] = {
        'values': [
          scope.length,
          active,
          due,
          scope.fold<int>(0, (n, d) => n + d.entries.length + d.journal.length),
        ],
      };
    }
    result['muffinDays'] = muffinDays;
    result['statsDays'] = statsDays;
    result['details'] = details;
    if (selectedId != null && scope.isNotEmpty) {
      result['selectedId'] = selectedId;
    }
    result['deadlines'] = {
      'summary':
          '${todayDeadlines.length} ${l10n.dueCount(todayDeadlines.length)}',
      'rows': dueRows,
    };
    result['therapyDays'] = therapies;
    return result;
  }
}
