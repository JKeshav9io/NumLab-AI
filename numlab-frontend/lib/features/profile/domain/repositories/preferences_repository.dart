import 'package:fpdart/fpdart.dart';
import 'package:numlab_frontend/core/error/failures.dart';
import 'package:numlab_frontend/features/profile/domain/entities/profile_preferences.dart';

abstract interface class PreferencesRepository {
  Future<Either<Failure, ProfilePreferences>> read();
  Future<Either<Failure, void>> save(ProfilePreferences preferences);
}
