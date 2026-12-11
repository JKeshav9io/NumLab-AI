import 'package:equatable/equatable.dart';

enum ThemePreference { light, dark, system }

class ProfilePreferences extends Equatable {
  const ProfilePreferences({
    this.theme = ThemePreference.system,
    this.defaultMethodId,
  });
  final ThemePreference theme;
  final String? defaultMethodId;
  @override
  List<Object?> get props => [theme, defaultMethodId];
}
