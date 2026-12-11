import 'package:aura_music/mood_theme.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('moodForTrack', () {
    test('recognizes calm and ambient track names', () {
      expect(moodForTrack('Rain at Night'), MoodTheme.dream);
      expect(moodForTrack('Ambient Piano'), MoodTheme.dream);
    });

    test('recognizes focus and high-energy track names', () {
      expect(moodForTrack('Deep Focus Mix'), MoodTheme.focus);
      expect(moodForTrack('Summer Dance Remix'), MoodTheme.pulse);
    });

    test('falls back to Aurora when the track gives no mood clues', () {
      expect(moodForTrack('Unknown Song'), MoodTheme.aurora);
    });
  });
}
