import 'package:material_ui/material_ui.dart';

class MoodTheme {
  const MoodTheme({
    required this.label,
    required this.primary,
    required this.secondary,
    required this.icon,
  });

  static const aurora = MoodTheme(
    label: 'Aurora',
    primary: Color(0xFF8F73FF),
    secondary: Color(0xFF68E3D0),
    icon: Icons.auto_awesome_rounded,
  );

  static const voyager = MoodTheme(
    label: 'Voyager',
    primary: Color(0xFFFFC766),
    secondary: Color(0xFFF2A47B),
    icon: Icons.explore_rounded,
  );

  static const navigator = MoodTheme(
    label: 'Navigator',
    primary: Color(0xFF36C89B),
    secondary: Color(0xFF9AF0D1),
    icon: Icons.navigation_rounded,
  );

  static const stargazer = MoodTheme(
    label: 'Stargazer',
    primary: Color(0xFF66C5E6),
    secondary: Color(0xFFFFD09A),
    icon: Icons.nights_stay_rounded,
  );

  static const dream = MoodTheme(
    label: 'Dream',
    primary: Color(0xFF8B7BFF),
    secondary: Color(0xFFFF9FCB),
    icon: Icons.nightlight_round,
  );

  static const focus = MoodTheme(
    label: 'Focus',
    primary: Color(0xFF3B9EBD),
    secondary: Color(0xFF70E1C1),
    icon: Icons.center_focus_strong_rounded,
  );

  static const pulse = MoodTheme(
    label: 'Pulse',
    primary: Color(0xFFEF5C86),
    secondary: Color(0xFFFFAD67),
    icon: Icons.bolt_rounded,
  );

  static const golden = MoodTheme(
    label: 'Golden',
    primary: Color(0xFFE7A951),
    secondary: Color(0xFFFFD883),
    icon: Icons.wb_sunny_rounded,
  );

  static const nature = MoodTheme(
    label: 'Nature',
    primary: Color(0xFF53B889),
    secondary: Color(0xFFB2E97D),
    icon: Icons.forest_rounded,
  );

  static const presets = [dream, focus, pulse, golden, nature];

  final String label;
  final Color primary;
  final Color secondary;
  final IconData icon;

  @override
  bool operator ==(Object other) => other is MoodTheme && other.label == label;

  @override
  int get hashCode => label.hashCode;
}

MoodTheme moodForTrack(String trackInfo) {
  final info = trackInfo.toLowerCase();
  if (_containsAny(info, const [
    'calm',
    'chill',
    'ambient',
    'night',
    'dream',
    'rain',
    'lullaby',
    'piano',
  ])) {
    return MoodTheme.dream;
  }
  if (_containsAny(info, const [
    'focus',
    'study',
    'work',
    'lofi',
    'lo-fi',
    'instrumental',
    'deep',
  ])) {
    return MoodTheme.focus;
  }
  if (_containsAny(info, const [
    'dance',
    'edm',
    'party',
    'remix',
    'energy',
    'workout',
    'rock',
  ])) {
    return MoodTheme.pulse;
  }
  if (_containsAny(info, const [
    'jazz',
    'soul',
    'love',
    'acoustic',
    'sun',
    'summer',
  ])) {
    return MoodTheme.golden;
  }
  if (_containsAny(info, const [
    'forest',
    'nature',
    'ocean',
    'earth',
    'green',
  ])) {
    return MoodTheme.nature;
  }
  return MoodTheme.aurora;
}

bool _containsAny(String text, List<String> words) {
  return words.any(text.contains);
}
