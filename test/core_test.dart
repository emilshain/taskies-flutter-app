import 'package:flutter_test/flutter_test.dart';
import 'package:taskies/core/models.dart';
import 'package:taskies/core/time_parse.dart';

void main() {
  group('AppSettings', () {
    test('encode/decode round trip keeps fields', () {
      final s = AppSettings()
        ..onboardingDone = true
        ..name = 'Emil'
        ..country = 'India'
        ..city = 'Mumbai'
        ..theme = 'midnight'
        ..hydrationEnabled = true
        ..hydrationMinutes = 30;
      final decoded = AppSettings.decode(s.encode());
      expect(decoded.onboardingDone, true);
      expect(decoded.name, 'Emil');
      expect(decoded.country, 'India');
      expect(decoded.city, 'Mumbai');
      expect(decoded.theme, 'midnight');
      expect(decoded.hydrationEnabled, true);
      expect(decoded.hydrationMinutes, 30);
    });

    test('decode handles missing keys with defaults', () {
      final decoded = AppSettings.decode('{}');
      expect(decoded.theme, 'coal');
      expect(decoded.geminiModel, 'gemini-2.5-flash');
      expect(decoded.showJosh, true);
      expect(decoded.country, '');
    });
  });

  group('parseWhen', () {
    final base = DateTime(2026, 12, 24, 10, 0);
    test('durations', () {
      expect(parseWhen('20m', now: base), base.add(const Duration(minutes: 20)));
      expect(parseWhen('in 2 hours', now: base), base.add(const Duration(hours: 2)));
      expect(parseWhen('30s', now: base), base.add(const Duration(seconds: 30)));
    });
    test('clock times', () {
      expect(parseWhen('5pm', now: base), DateTime(2026, 12, 24, 17, 0));
      expect(parseWhen('tomorrow 9am', now: base), DateTime(2026, 12, 25, 9, 0));
      expect(parseWhen('9am', now: base), DateTime(2026, 12, 25, 9, 0));
      expect(parseWhen('tonight', now: base), DateTime(2026, 12, 24, 20, 0));
    });
    test('invalid input returns null', () {
      expect(parseWhen('sometime later', now: base), isNull);
      expect(parseWhen('', now: base), isNull);
    });
  });

  group('alarms and days', () {
    test('parseDaysMask', () {
      expect(parseDaysMask(['daily']), 0x7F);
      expect(parseDaysMask(['weekdays']), 0x1F);
      expect(parseDaysMask(['weekends']), 0x60);
      expect(parseDaysMask(['mon', 'wed', 'fri']), 0x15);
      expect(parseDaysMask([]), 0x7F);
    });
    test('formatDaysLabel', () {
      expect(formatDaysLabel(0), 'Once');
      expect(formatDaysLabel(0x7F), 'Every day');
      expect(formatDaysLabel(0x1F), 'Weekdays');
      expect(formatDaysLabel(0x60), 'Weekends');
    });
    test('nextAlarmTime picks next occurrence', () {
      final now = DateTime(2026, 12, 24, 10, 0); // Thursday
      expect(nextAlarmTime(9, 0, 0, now: now), DateTime(2026, 12, 25, 9, 0));
      expect(nextAlarmTime(11, 0, 0, now: now), DateTime(2026, 12, 24, 11, 0));
      expect(nextAlarmTime(9, 0, 0x1F, now: now), DateTime(2026, 12, 25, 9, 0));
      expect(nextAlarmTime(9, 0, 1 << 6, now: now), DateTime(2026, 12, 27, 9, 0));
    });
  });

  group('models', () {
    test('TierList items round trip', () {
      final list = TierList(
        id: 't1',
        title: 'Pizza',
        updatedAt: DateTime(2026, 1, 1),
        items: [
          TierItem(id: 'i1', text: 'Pepperoni', tier: 'S'),
          TierItem(id: 'i2', text: 'Pineapple'),
        ],
      );
      final decoded = TierList.decodeItems(list.encodeItems());
      expect(decoded.length, 2);
      expect(decoded[0].tier, 'S');
      expect(decoded[1].tier, 'unranked');
    });
    test('Alarm labels', () {
      final a = Alarm(id: 'a1', hour: 7, minute: 5, daysMask: 0x1F, label: 'Wake up');
      expect(a.timeLabel, '07:05');
      expect(a.daysLabel, 'Weekdays');
    });
  });
}
