import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nas_home/data/datasources/music_dl_datasource.dart';
import 'package:nas_home/data/repositories/music_dl_repository_impl.dart';
import 'package:nas_home/domain/music_dl_exception.dart';

class _MockMusicDlDataSource extends Mock implements MusicDlDataSource {}

void main() {
  late _MockMusicDlDataSource source;
  late MusicDlRepositoryImpl repository;

  setUp(() {
    source = _MockMusicDlDataSource();
    repository = MusicDlRepositoryImpl(source);
  });

  test('Dio de conexão vira frase curta', () {
    when(() => source.getJobs()).thenThrow(
      DioException(
        requestOptions: RequestOptions(path: '/jobs'),
        type: DioExceptionType.connectionError,
      ),
    );

    expect(
      repository.getJobs(),
      throwsA(
        isA<MusicDlException>()
            .having((error) => error.offline, 'offline', true)
            .having(
              (error) => error.toString(),
              'toString',
              MusicDlException.offlineMessage,
            ),
      ),
    );
  });

  test('resposta do MUSIC_DL não vira dump do Dio', () {
    when(() => source.inspect(any())).thenThrow(
      DioException(
        requestOptions: RequestOptions(path: '/inspect'),
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: RequestOptions(path: '/inspect'),
          statusCode: 500,
        ),
      ),
    );

    expect(
      repository.inspect('https://music.youtube.com/watch?v=abc'),
      throwsA(
        isA<MusicDlException>()
            .having((error) => error.offline, 'offline', false)
            .having(
              (error) => error.toString(),
              'toString',
              'MUSIC_DL respondeu 500.',
            ),
      ),
    );
  });
}
