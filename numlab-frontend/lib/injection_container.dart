import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get_it/get_it.dart';
import 'package:logger/logger.dart';
import 'package:numlab_frontend/core/network/dio_client.dart';
import 'package:numlab_frontend/core/network/interceptors/auth_interceptor.dart';
import 'package:numlab_frontend/core/router/app_router.dart';
import 'package:numlab_frontend/core/storage/secure_storage_service.dart';
import 'package:numlab_frontend/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:numlab_frontend/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:numlab_frontend/features/auth/domain/repositories/auth_repository.dart';
import 'package:numlab_frontend/features/auth/domain/usecases/usecases.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/explanations/data/datasources/datasources.dart';
import 'package:numlab_frontend/features/explanations/data/repositories/repositories.dart';
import 'package:numlab_frontend/features/explanations/domain/repositories/repositories.dart';
import 'package:numlab_frontend/features/explanations/domain/usecases/usecases.dart';
import 'package:numlab_frontend/features/explanations/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/history/data/datasources/datasources.dart';
import 'package:numlab_frontend/features/history/data/repositories/repositories.dart';
import 'package:numlab_frontend/features/history/domain/repositories/repositories.dart';
import 'package:numlab_frontend/features/history/domain/usecases/usecases.dart';
import 'package:numlab_frontend/features/history/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/profile/data/repositories/preferences_repository_impl.dart';
import 'package:numlab_frontend/features/profile/domain/repositories/preferences_repository.dart';
import 'package:numlab_frontend/features/profile/presentation/bloc/preferences_bloc.dart';
import 'package:numlab_frontend/features/reports/data/datasources/report_remote_data_source.dart';
import 'package:numlab_frontend/features/reports/data/repositories/report_repository_impl.dart';
import 'package:numlab_frontend/features/reports/domain/repositories/report_repository.dart';
import 'package:numlab_frontend/features/reports/domain/usecases/usecases.dart';
import 'package:numlab_frontend/features/reports/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/reports/presentation/bloc/report_delivery_bloc.dart';
import 'package:numlab_frontend/features/reports/presentation/services/report_delivery.dart';
import 'package:numlab_frontend/features/reports/presentation/services/report_preview_renderer.dart';
import 'package:numlab_frontend/features/reports/presentation/services/report_sharing.dart';
import 'package:numlab_frontend/features/solvers/data/datasources/solver_remote_data_source.dart';
import 'package:numlab_frontend/features/solvers/data/repositories/solver_repository_impl.dart';
import 'package:numlab_frontend/features/solvers/domain/repositories/solver_repository.dart';
import 'package:numlab_frontend/features/solvers/domain/usecases/usecases.dart';
import 'package:numlab_frontend/features/solvers/presentation/bloc/bloc.dart';

/// Global service locator instance.
final GetIt sl = GetIt.instance;

/// Bootstraps dependency injection across all layers.
/// Must be invoked in the app entrypoint before runApp.
Future<void> initDependencies() async {
  // 1. Core Utilities & Logging
  sl
    ..registerSingleton<StreamController<void>>(
      StreamController<void>.broadcast(),
      dispose: (controller) => controller.close(),
    )
    ..registerLazySingleton<Logger>(
      () => Logger(
        printer: PrettyPrinter(
          methodCount: 0,
          errorMethodCount: 5,
        ),
      ),
    )
    // 2. Storage Layer
    ..registerLazySingleton<FlutterSecureStorage>(
      () => const FlutterSecureStorage(
        iOptions: IOSOptions(
          accessibility: KeychainAccessibility.first_unlock,
        ),
      ),
    )
    ..registerLazySingleton<SecureStorageService>(
      () => SecureStorageServiceImpl(storage: sl<FlutterSecureStorage>()),
    )
    ..registerLazySingleton<PreferencesRepository>(
      () => PreferencesRepositoryImpl(storage: sl<FlutterSecureStorage>()),
    )
    ..registerLazySingleton<PreferencesBloc>(
      () => PreferencesBloc(repository: sl<PreferencesRepository>()),
      dispose: (bloc) => bloc.close(),
    )
    // 3. Network Layer
    ..registerLazySingleton<Dio>(
      () => DioClient.create(
        secureStorageService: sl<SecureStorageService>(),
        onSessionRevoked: () {
          if (sl.isRegistered<AuthBloc>()) {
            sl<AuthBloc>().notifySessionRevoked();
          }
        },
      ),
    )
    // 4. Auth Feature (Data, Domain, and Presentation BLoC)
    ..registerLazySingleton<AuthRemoteDataSource>(
      () => AuthRemoteDataSourceImpl(dio: sl<Dio>()),
    )
    ..registerLazySingleton<AuthRepository>(
      () => AuthRepositoryImpl(remoteDataSource: sl<AuthRemoteDataSource>()),
    )
    ..registerLazySingleton<RegisterUseCase>(
      () => RegisterUseCase(sl<AuthRepository>()),
    )
    ..registerLazySingleton<LoginUseCase>(
      () => LoginUseCase(sl<AuthRepository>()),
    )
    ..registerLazySingleton<RefreshTokenUseCase>(
      () => RefreshTokenUseCase(sl<AuthRepository>()),
    )
    ..registerLazySingleton<LogoutUseCase>(
      () => LogoutUseCase(sl<AuthRepository>()),
    )
    ..registerLazySingleton<LogoutAllUseCase>(
      () => LogoutAllUseCase(sl<AuthRepository>()),
    )
    ..registerLazySingleton<GetCurrentUserUseCase>(
      () => GetCurrentUserUseCase(sl<AuthRepository>()),
    )
    ..registerLazySingleton<UpdateUserNameUseCase>(
      () => UpdateUserNameUseCase(sl<AuthRepository>()),
    )
    ..registerLazySingleton<AuthBloc>(
      () => AuthBloc(
        secureStorageService: sl<SecureStorageService>(),
        loginUseCase: sl<LoginUseCase>(),
        registerUseCase: sl<RegisterUseCase>(),
        refreshTokenUseCase: sl<RefreshTokenUseCase>(),
        logoutUseCase: sl<LogoutUseCase>(),
        logoutAllUseCase: sl<LogoutAllUseCase>(),
        getCurrentUserUseCase: sl<GetCurrentUserUseCase>(),
        updateUserNameUseCase: sl<UpdateUserNameUseCase>(),
        onSessionChanging: () {
          sl<Dio>().interceptors
              .whereType<AuthInterceptor>()
              .single
              .invalidateSession();
        },
        onSessionStarted: () {
          for (final interceptor
              in sl<Dio>().interceptors.whereType<AuthInterceptor>()) {
            interceptor.resetSession();
          }
        },
      ),
    )
    // 5. Routing (Protected by AuthBloc)
    ..registerLazySingleton<AppRouter>(
      () => AppRouter(authBloc: sl<AuthBloc>()),
    )
    // 6. Solvers Feature (Data & Domain)
    ..registerLazySingleton<SolverRemoteDataSource>(
      () => SolverRemoteDataSourceImpl(dio: sl<Dio>()),
    )
    ..registerLazySingleton<SolverRepository>(
      () => SolverRepositoryImpl(
        remoteDataSource: sl<SolverRemoteDataSource>(),
        secureStorageService: sl<SecureStorageService>(),
        onRunSaved: () => sl<StreamController<void>>().add(null),
      ),
    )
    ..registerLazySingleton<ExecuteSolverUseCase>(
      () => ExecuteSolverUseCase(sl<SolverRepository>()),
    )
    ..registerFactory<SolverFormBloc>(
      () => SolverFormBloc(
        executeSolverUseCase: sl<ExecuteSolverUseCase>(),
      ),
    )
    // 7. History Feature (Data & Domain)
    ..registerLazySingleton<HistoryRemoteDataSource>(
      () => HistoryRemoteDataSourceImpl(dio: sl<Dio>()),
    )
    ..registerLazySingleton<HistoryRepository>(
      () => HistoryRepositoryImpl(
        remoteDataSource: sl<HistoryRemoteDataSource>(),
      ),
    )
    ..registerLazySingleton<GetHistoryRunsUseCase>(
      () => GetHistoryRunsUseCase(sl<HistoryRepository>()),
    )
    ..registerLazySingleton<GetHistoryRunByIdUseCase>(
      () => GetHistoryRunByIdUseCase(sl<HistoryRepository>()),
    )
    ..registerFactory<HistoryBloc>(
      () => HistoryBloc(
        getHistoryRunsUseCase: sl<GetHistoryRunsUseCase>(),
        getHistoryRunByIdUseCase: sl<GetHistoryRunByIdUseCase>(),
        historyChanges: sl<StreamController<void>>().stream,
      ),
    )
    // 8. Explanations Feature (Data, Domain & Presentation)
    ..registerLazySingleton<ExplanationRemoteDataSource>(
      () => ExplanationRemoteDataSourceImpl(dio: sl<Dio>()),
    )
    ..registerLazySingleton<ExplanationRepository>(
      () => ExplanationRepositoryImpl(
        remoteDataSource: sl<ExplanationRemoteDataSource>(),
        secureStorageService: sl<SecureStorageService>(),
      ),
    )
    ..registerLazySingleton<ExplainUseCase>(
      () => ExplainUseCase(sl<ExplanationRepository>()),
    )
    ..registerFactory<ExplanationBloc>(
      () => ExplanationBloc(
        explainUseCase: sl<ExplainUseCase>(),
      ),
    )
    // 9. Reports Feature (Data, Domain & Presentation BLoC)
    ..registerLazySingleton<ReportRemoteDataSource>(
      () => ReportRemoteDataSourceImpl(dio: sl<Dio>()),
    )
    ..registerLazySingleton<ReportRepository>(
      () => ReportRepositoryImpl(
        remoteDataSource: sl<ReportRemoteDataSource>(),
      ),
    )
    ..registerLazySingleton<GenerateReportUseCase>(
      () => GenerateReportUseCase(sl<ReportRepository>()),
    )
    ..registerFactory<ReportBloc>(
      () => ReportBloc(generateReportUseCase: sl<GenerateReportUseCase>()),
    )
    ..registerLazySingleton<ReportDelivery>(
      () => const FilePickerReportDelivery(),
    )
    ..registerLazySingleton<ReportPreviewRenderer>(
      () => const PdfrxReportPreviewRenderer(),
    )
    ..registerLazySingleton<ReportSharing>(
      SharePlusReportSharing.new,
    )
    ..registerFactory<ReportDeliveryBloc>(
      () => ReportDeliveryBloc(
        delivery: sl<ReportDelivery>(),
        sharing: sl<ReportSharing>(),
      ),
    );
}
