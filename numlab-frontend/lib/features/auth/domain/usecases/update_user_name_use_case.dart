import 'package:fpdart/fpdart.dart';
import 'package:numlab_frontend/core/error/failures.dart';
import 'package:numlab_frontend/features/auth/domain/entities/user.dart';
import 'package:numlab_frontend/features/auth/domain/repositories/auth_repository.dart';

class UpdateUserNameUseCase {
  const UpdateUserNameUseCase(this._repository);
  final AuthRepository _repository;

  Future<Either<Failure, User>> call(String name) async =>
      (await _repository.updateName(name)).map((model) => model.toEntity());
}
