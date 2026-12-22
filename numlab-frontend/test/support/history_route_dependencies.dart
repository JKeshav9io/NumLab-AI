import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numlab_frontend/features/history/data/datasources/history_remote_data_source.dart';
import 'package:numlab_frontend/features/history/data/repositories/history_repository_impl.dart';
import 'package:numlab_frontend/features/history/domain/usecases/usecases.dart';
import 'package:numlab_frontend/features/history/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/injection_container.dart';

/// Router-only tests still mount the parent History route for detail URLs.
void registerHistoryRouteDependencies() {
  if (sl.isRegistered<HistoryBloc>()) return;
  final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3000/api/v1'));
  addDioTeardown(dio);
  final repository = HistoryRepositoryImpl(
    remoteDataSource: HistoryRemoteDataSourceImpl(dio: dio),
  );
  sl.registerFactory<HistoryBloc>(
    () => HistoryBloc(
      getHistoryRunsUseCase: GetHistoryRunsUseCase(repository),
      getHistoryRunByIdUseCase: GetHistoryRunByIdUseCase(repository),
    ),
  );
}

void addDioTeardown(Dio dio) {
  addTearDown(() async {
    if (sl.isRegistered<HistoryBloc>()) await sl.unregister<HistoryBloc>();
    dio.close(force: true);
  });
}
