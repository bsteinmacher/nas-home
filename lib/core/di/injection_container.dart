import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dio/dio.dart';
import '../network/nas_reachability.dart';
import '../../data/datasources/seerr_datasource.dart';
import '../../data/datasources/lidarr_datasource.dart';
import '../../data/datasources/music_dl_datasource.dart';
import '../../data/datasources/registry_datasource.dart';
import '../../data/repositories/seerr_repository_impl.dart';
import '../../data/repositories/lidarr_repository_impl.dart';
import '../../data/repositories/music_dl_repository_impl.dart';
import '../../data/repositories/nas_repository_impl.dart';
import '../../data/repositories/registry_repository_impl.dart';
import '../../domain/repositories/seerr_repository.dart';
import '../../domain/repositories/lidarr_repository.dart';
import '../../domain/repositories/music_dl_repository.dart';
import '../../domain/repositories/nas_repository.dart';
import '../../domain/repositories/registry_repository.dart';
import '../../domain/usecases/get_services_status.dart';
import '../../domain/usecases/get_hardware_info.dart';
import '../../domain/usecases/seerr_usecases.dart';
import '../../domain/usecases/lidarr_usecases.dart';
import '../../domain/usecases/music_dl_usecases.dart';
import '../../domain/usecases/sync_registry_config.dart';
import '../../presentation/blocs/seerr_bloc.dart';
import '../../presentation/blocs/lidarr_bloc.dart';
import '../../presentation/blocs/music_dl_bloc.dart';
import '../../presentation/blocs/nas_status_bloc.dart';

final sl = GetIt.instance;

Future<void> init() async {
  //! External
  final sharedPreferences = await SharedPreferences.getInstance();
  sl.registerLazySingleton(() => sharedPreferences);
  sl.registerLazySingleton(
    () => Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 3),
        sendTimeout: const Duration(seconds: 8),
        receiveTimeout: const Duration(seconds: 8),
      ),
    ),
  );
  sl.registerLazySingleton(() => const NasReachability());

  //! Core

  //! Data
  sl.registerLazySingleton<RegistryDataSource>(
    () => RegistryDataSourceImpl(dio: sl()),
  );
  sl.registerLazySingleton<NasRepository>(
    () => NasRepositoryImpl(sl(), sl(), preferences: sl()),
  );
  sl.registerLazySingleton<RegistryRepository>(
    () => RegistryRepositoryImpl(dataSource: sl(), sharedPreferences: sl()),
  );

  sl.registerLazySingleton<SeerrDataSource>(
    () => SeerrDataSourceImpl(dio: sl(), sharedPreferences: sl()),
  );
  sl.registerLazySingleton<SeerrRepository>(() => SeerrRepositoryImpl(sl()));

  // Lidarr (Music Request Service)
  sl.registerLazySingleton<LidarrDataSource>(
    () => LidarrDataSourceImpl(dio: sl(), sharedPreferences: sl()),
  );
  sl.registerLazySingleton<LidarrRepository>(() => LidarrRepositoryImpl(sl()));

  sl.registerLazySingleton<MusicDlDataSource>(
    () => MusicDlDataSourceImpl(dio: sl(), sharedPreferences: sl()),
  );
  sl.registerLazySingleton<MusicDlRepository>(
    () => MusicDlRepositoryImpl(sl()),
  );

  //! Domain
  sl.registerLazySingleton(() => GetServicesStatusUseCase(sl(), sl()));
  sl.registerLazySingleton(() => GetHardwareInfoUseCase(sl()));
  sl.registerLazySingleton(() => SearchSeerrUseCase(sl()));
  sl.registerLazySingleton(() => GetTrendingSeerrUseCase(sl()));
  sl.registerLazySingleton(() => GetSeerrDetailsUseCase(sl()));
  sl.registerLazySingleton(() => RequestSeerrUseCase(sl()));
  sl.registerLazySingleton(() => SyncRegistryConfigUseCase(sl()));

  // Lidarr (Music)
  sl.registerLazySingleton(() => SearchArtistsUseCase(sl()));
  sl.registerLazySingleton(() => GetLibraryArtistsUseCase(sl()));
  sl.registerLazySingleton(() => RequestArtistUseCase(sl()));
  sl.registerLazySingleton(() => GetAlbumsUseCase(sl()));
  sl.registerLazySingleton(() => GetAlbumUseCase(sl()));
  sl.registerLazySingleton(() => LookupAlbumsUseCase(sl()));
  sl.registerLazySingleton(() => GetTracksUseCase(sl()));
  sl.registerLazySingleton(() => SearchAlbumUseCase(sl()));
  sl.registerLazySingleton(() => SearchArtistDiscographyUseCase(sl()));
  sl.registerLazySingleton(() => GetLidarrCommandStatusUseCase(sl()));

  sl.registerLazySingleton(() => GetMusicFoldersUseCase(sl()));
  sl.registerLazySingleton(() => CreateMusicFolderUseCase(sl()));
  sl.registerLazySingleton(() => GetMusicJobsUseCase(sl()));
  sl.registerLazySingleton(() => GetMusicJobUseCase(sl()));
  sl.registerLazySingleton(() => InspectMusicUrlUseCase(sl()));
  sl.registerLazySingleton(() => CreateMusicJobUseCase(sl()));
  sl.registerLazySingleton(() => ResyncMusicFolderUseCase(sl()));

  //! Presentation
  sl.registerFactory(
    () => NasStatusBloc(
      getServicesStatus: sl(),
      getHardwareInfo: sl(),
      sharedPreferences: sl(),
      nasRepository: sl(),
    ),
  );
  sl.registerFactory(
    () => SeerrBloc(
      searchSeerr: sl(),
      getTrendingSeerr: sl(),
      getSeerrDetails: sl(),
      requestSeerr: sl(),
    ),
  );
  sl.registerFactory(
    () => LidarrBloc(
      searchArtists: sl(),
      getLibraryArtists: sl(),
      requestArtist: sl(),
      getAlbums: sl(),
      getAlbum: sl(),
      lookupAlbums: sl(),
      getTracks: sl(),
      searchAlbum: sl(),
      searchArtistDiscography: sl(),
      getCommandStatus: sl(),
      sharedPreferences: sl(),
    ),
  );
  sl.registerFactory(
    () => MusicDlBloc(
      getFolders: sl(),
      createFolder: sl(),
      getJobs: sl(),
      inspectUrl: sl(),
      createJob: sl(),
      resyncFolder: sl(),
    ),
  );
}
