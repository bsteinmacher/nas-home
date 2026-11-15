import 'package:dio/dio.dart';
import '../../domain/entities/music_dl.dart';
import '../../domain/music_dl_exception.dart';
import '../../domain/repositories/music_dl_repository.dart';
import '../datasources/music_dl_datasource.dart';

class MusicDlRepositoryImpl implements MusicDlRepository {
  final MusicDlDataSource dataSource;

  MusicDlRepositoryImpl(this.dataSource);

  Future<T> _guard<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on DioException catch (error) {
      if (_isOffline(error)) throw const MusicDlException.offline();
      throw MusicDlException(_message(error));
    }
  }

  bool _isOffline(DioException error) {
    return error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.connectionError;
  }

  String _message(DioException error) {
    final data = error.response?.data;
    if (data is Map) {
      for (final key in ['message', 'detail', 'error']) {
        final value = data[key];
        if (value is String && value.trim().isNotEmpty) return value.trim();
      }
    }
    final code = error.response?.statusCode;
    if (code != null) return 'MUSIC_DL respondeu $code.';
    return 'Falha no MUSIC_DL.';
  }

  @override
  Future<List<MusicFolder>> getFolders() => _guard(dataSource.getFolders);

  @override
  Future<List<MusicFolder>> createFolder(String name) =>
      _guard(() => dataSource.createFolder(name));

  @override
  Future<List<MusicDlJob>> getJobs() => _guard(dataSource.getJobs);

  @override
  Future<MusicDlJob> getJob(String id) => _guard(() => dataSource.getJob(id));

  @override
  Future<MusicDlInspection> inspect(String url) =>
      _guard(() => dataSource.inspect(url));

  @override
  Future<MusicDlJob> createJob({
    required String url,
    String? folder,
    bool setAlbum = true,
    String? kind,
    String? artist,
    String? album,
    String? title,
  }) => _guard(
    () => dataSource.createJob(
      url: url,
      folder: folder,
      setAlbum: setAlbum,
      kind: kind,
      artist: artist,
      album: album,
      title: title,
    ),
  );

  @override
  Future<MusicDlJob> resyncFolder(String name) =>
      _guard(() => dataSource.resyncFolder(name));
}
