import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nas_home/domain/entities/nas_service.dart';
import 'package:nas_home/domain/nas_request_exception.dart';
import 'package:nas_home/domain/usecases/get_hardware_info.dart';
import 'package:nas_home/domain/usecases/get_services_status.dart';
import 'package:nas_home/presentation/blocs/nas_status_bloc.dart';

import '../helpers/fixtures.dart';
import '../helpers/mocks.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late MockNasRepository repository;
  late MockSharedPreferences prefs;

  setUpAll(registerTestFallbackValues);

  setUp(() {
    repository = MockNasRepository();
    prefs = MockSharedPreferences();
    reset(prefs);
    when(() => prefs.getString('nas_url')).thenReturn('192.168.1.99');
    when(() => prefs.getString('registry_token')).thenReturn('token');

    when(() => repository.getServices()).thenAnswer((_) async => testServices);
    when(
      () => repository.getServicesWithUpdates(
        any(),
        any(),
        force: any(named: 'force'),
      ),
    ).thenAnswer((_) async => testServices);
    when(
      () => repository.checkServiceStatus(
        any(),
        any(),
        hostHeader: any(named: 'hostHeader'),
        publicName: any(named: 'publicName'),
      ),
    ).thenAnswer((_) async => true);
    when(
      () => repository.getHardwareInfo(any()),
    ).thenAnswer((_) async => testHardwareInfo);
    when(
      () => repository.getServicesReachability(any(), any()),
    ).thenAnswer((_) async => null);
    when(
      () => repository.refreshServiceUpdateInfo(any(), any(), any()),
    ).thenAnswer(
      (_) async => serviceWithUpdate(
        localVersion: 'v2.0.0',
      ).copyWith(updateAvailable: false),
    );
    when(() => repository.cancelInFlight()).thenAnswer((_) {});
    when(
      () => repository.updateService(
        any(),
        any(),
        any(),
        containerName: any(named: 'containerName'),
      ),
    ).thenAnswer((_) async {});
  });

  NasStatusBloc buildBloc() {
    return NasStatusBloc(
      getServicesStatus: GetServicesStatusUseCase(repository),
      getHardwareInfo: GetHardwareInfoUseCase(repository),
      sharedPreferences: prefs,
      nasRepository: repository,
    );
  }

  group('validacoes de configuracao', () {
    blocTest<NasStatusBloc, NasStatusState>(
      'refresh sem URL do NAS emite erro de configuracao',
      setUp: () {
        when(() => prefs.getString('nas_url')).thenReturn(null);
        when(() => prefs.getString('registry_token')).thenReturn(null);
      },
      build: buildBloc,
      act: (bloc) => bloc.add(const RefreshRequested()),
      expect: () => [isA<Loading>(), isA<Error>()],
      verify: (bloc) {
        expect((bloc.state as Error).message, contains('URL do NAS'));
      },
    );

    blocTest<NasStatusBloc, NasStatusState>(
      'refresh com token vazio emite erro de configuracao',
      setUp: () {
        when(() => prefs.getString('registry_token')).thenReturn(null);
      },
      build: buildBloc,
      act: (bloc) => bloc.add(const RefreshRequested()),
      expect: () => [isA<Loading>(), isA<Error>()],
      verify: (bloc) {
        expect((bloc.state as Error).message, contains('token'));
      },
    );

    final missingTokenNotices = <NasNotice>[];
    blocTest<NasStatusBloc, NasStatusState>(
      'update sem token configurado avisa e mantem o dashboard',
      setUp: () {
        missingTokenNotices.clear();
        when(() => prefs.getString('registry_token')).thenReturn(null);
      },
      seed: () => Loaded([serviceWithUpdate()], testHardwareInfo),
      build: () {
        final bloc = buildBloc();
        bloc.notices.listen(missingTokenNotices.add);
        return bloc;
      },
      act: (bloc) => bloc.add(const UpdateServiceRequested('Jellyfin')),
      expect: () => [],
      verify: (bloc) {
        expect(bloc.state, isA<Loaded>());
        expect(missingTokenNotices.single.message, contains('token'));
        verifyNever(
          () => repository.updateService(
            any(),
            any(),
            any(),
            containerName: any(named: 'containerName'),
          ),
        );
      },
    );
  });

  group('refresh (carregamento do dashboard)', () {
    blocTest<NasStatusBloc, NasStatusState>(
      'refresh com sucesso emite Loading e depois Loaded com servicos e hardware',
      build: buildBloc,
      act: (bloc) => bloc.add(const RefreshRequested()),
      expect: () => [isA<Loading>(), isA<Loaded>()],
      verify: (bloc) {
        final loaded = bloc.state as Loaded;
        expect(loaded.services, hasLength(testServices.length));
        expect(loaded.hardwareInfo, testHardwareInfo);
      },
    );

    blocTest<NasStatusBloc, NasStatusState>(
      'refresh manual com dados carregados NAO mostra loading em tela cheia',
      seed: () => Loaded(testServices, testHardwareInfo),
      build: buildBloc,
      act: (bloc) => bloc.add(const RefreshRequested()),
      expect: () => [isA<Loaded>()],
    );
  });

  group('update de servico', () {
    blocTest<NasStatusBloc, NasStatusState>(
      'update com sucesso emite updating e recarrega o servico atualizado',
      seed: () => Loaded([serviceWithUpdate()], testHardwareInfo),
      build: buildBloc,
      act: (bloc) => bloc.add(const UpdateServiceRequested('Jellyfin')),
      wait: const Duration(seconds: 6),
      expect: () => [isA<Updating>(), isA<Loaded>()],
      verify: (bloc) {
        verify(
          () => repository.updateService(
            any(),
            any(),
            'Jellyfin',
            containerName: 'jellyfin',
          ),
        ).called(1);
        verify(
          () => repository.refreshServiceUpdateInfo(any(), any(), any()),
        ).called(1);
        final loaded = bloc.state as Loaded;
        final jellyfin = loaded.services.firstWhere(
          (s) => s.name == 'Jellyfin',
        );
        expect(jellyfin.localVersion, 'v2.0.0');
        expect(jellyfin.updateAvailable, isFalse);
      },
    );

    final failureNotices = <NasNotice>[];
    blocTest<NasStatusBloc, NasStatusState>(
      'update com falha preserva o dashboard e avisa sem trocar a tela',
      seed: () => Loaded([serviceWithUpdate()], testHardwareInfo),
      build: () {
        final bloc = buildBloc();
        bloc.notices.listen(failureNotices.add);
        return bloc;
      },
      setUp: () {
        failureNotices.clear();
        when(
          () => repository.updateService(
            any(),
            any(),
            any(),
            containerName: any(named: 'containerName'),
          ),
        ).thenThrow(Exception('registry down'));
      },
      act: (bloc) => bloc.add(const UpdateServiceRequested('Jellyfin')),
      expect: () => [isA<Updating>(), isA<Loaded>()],
      verify: (bloc) {
        expect(bloc.state, isA<Loaded>());
        expect(failureNotices.single.message, contains('Falha ao atualizar'));
      },
    );

    final batchNotices = <NasNotice>[];
    blocTest<NasStatusBloc, NasStatusState>(
      'update all atualiza os pendentes em sequencia e termina Loaded',
      seed:
          () => Loaded([
            serviceWithUpdate(name: 'Jellyfin'),
            serviceWithUpdate(name: 'Radarr', containerName: 'radarr'),
          ], testHardwareInfo),
      build: () {
        final bloc = buildBloc();
        bloc.notices.listen(batchNotices.add);
        return bloc;
      },
      setUp: () {
        batchNotices.clear();
        when(
          () => repository.refreshServiceUpdateInfo(any(), any(), any()),
        ).thenAnswer((invocation) async {
          final current = invocation.positionalArguments[2] as NasService;
          return current.copyWith(
            updateAvailable: false,
            localVersion: 'v2.0.0',
          );
        });
      },
      act: (bloc) => bloc.add(const UpdateAllRequested()),
      wait: const Duration(seconds: 12),
      expect:
          () => [
            isA<Updating>().having(
              (state) => state.serviceName,
              'name',
              'Jellyfin',
            ),
            isA<Updating>().having(
              (state) => state.serviceName,
              'name',
              'Radarr',
            ),
            isA<Loaded>(),
          ],
      verify: (bloc) {
        verify(
          () => repository.updateService(
            any(),
            any(),
            'Jellyfin',
            containerName: 'jellyfin',
          ),
        ).called(1);
        verify(
          () => repository.updateService(
            any(),
            any(),
            'Radarr',
            containerName: 'radarr',
          ),
        ).called(1);
        final loaded = bloc.state as Loaded;
        expect(
          loaded.services.every((service) => !service.updateAvailable),
          isTrue,
        );
        expect(batchNotices.map((notice) => notice.message), [
          'Atualizando JELLYFIN.',
          'Atualizando RADARR.',
          '2 serviços atualizados.',
        ]);
        expect(batchNotices[0].kind, NasNoticeKind.info);
        expect(batchNotices.last.kind, NasNoticeKind.success);
      },
    );

    blocTest<NasStatusBloc, NasStatusState>(
      'update sem estado Loaded e ignorado',
      build: buildBloc,
      act: (bloc) => bloc.add(const UpdateServiceRequested('Jellyfin')),
      expect: () => [],
      verify: (bloc) {
        verifyNever(
          () => repository.updateService(
            any(),
            any(),
            any(),
            containerName: any(named: 'containerName'),
          ),
        );
      },
    );

    final offlineNotices = <NasNotice>[];
    blocTest<NasStatusBloc, NasStatusState>(
      'update all para na primeira queda de conexão',
      seed:
          () => Loaded([
            serviceWithUpdate(name: 'Jellyfin'),
            serviceWithUpdate(name: 'Radarr', containerName: 'radarr'),
          ], testHardwareInfo),
      build: () {
        final bloc = buildBloc();
        bloc.notices.listen(offlineNotices.add);
        return bloc;
      },
      setUp: () {
        offlineNotices.clear();
        when(
          () => repository.updateService(
            any(),
            any(),
            any(),
            containerName: any(named: 'containerName'),
          ),
        ).thenThrow(const NasRequestException.offline());
      },
      act: (bloc) => bloc.add(const UpdateAllRequested()),
      expect:
          () => [
            isA<Updating>().having(
              (state) => state.serviceName,
              'name',
              'Jellyfin',
            ),
            isA<Loaded>(),
          ],
      verify: (bloc) {
        verify(
          () => repository.updateService(
            any(),
            any(),
            'Jellyfin',
            containerName: 'jellyfin',
          ),
        ).called(1);
        verifyNever(
          () => repository.updateService(
            any(),
            any(),
            'Radarr',
            containerName: any(named: 'containerName'),
          ),
        );
        expect(bloc.state, isA<Loaded>());
        expect(offlineNotices.map((notice) => notice.message), [
          'Atualizando JELLYFIN.',
          'Sem conexão com o NAS. Atualização interrompida.',
        ]);
      },
    );

    blocTest<NasStatusBloc, NasStatusState>(
      'refresh durante update cancela a espera e termina Loaded',
      seed: () => Loaded([serviceWithUpdate()], testHardwareInfo),
      build: buildBloc,
      setUp: () {
        final hang = Completer<void>();
        when(() => repository.cancelInFlight()).thenAnswer((_) {
          if (!hang.isCompleted) {
            hang.completeError(const NasRequestException.cancelled());
          }
        });
        when(
          () => repository.updateService(
            any(),
            any(),
            any(),
            containerName: any(named: 'containerName'),
          ),
        ).thenAnswer((_) => hang.future);
      },
      act: (bloc) async {
        bloc.add(const UpdateServiceRequested('Jellyfin'));
        await bloc.stream.firstWhere((state) => state is Updating);
        bloc.add(const RefreshRequested());
      },
      expect: () => [isA<Updating>(), isA<Loaded>(), isA<Loaded>()],
      verify: (bloc) {
        verify(() => repository.cancelInFlight()).called(1);
        expect(bloc.state, isA<Loaded>());
        verifyNever(
          () => repository.refreshServiceUpdateInfo(any(), any(), any()),
        );
      },
    );
  });

  group('check de update de um servico', () {
    blocTest<NasStatusBloc, NasStatusState>(
      'check emite CheckingUpdate e Loaded com servico atualizado',
      seed: () => Loaded([serviceWithUpdate()], testHardwareInfo),
      build: buildBloc,
      act: (bloc) => bloc.add(const CheckServiceUpdateRequested('Jellyfin')),
      expect: () => [isA<CheckingUpdate>(), isA<Loaded>()],
      verify: (bloc) {
        verify(
          () => repository.refreshServiceUpdateInfo(any(), any(), any()),
        ).called(1);
      },
    );

    blocTest<NasStatusBloc, NasStatusState>(
      'check sem token configurado e ignorado',
      seed: () => Loaded([serviceWithUpdate()], testHardwareInfo),
      setUp: () {
        when(() => prefs.getString('registry_token')).thenReturn(null);
      },
      build: buildBloc,
      act: (bloc) => bloc.add(const CheckServiceUpdateRequested('Jellyfin')),
      expect: () => [],
      verify: (bloc) {
        verifyNever(
          () => repository.refreshServiceUpdateInfo(any(), any(), any()),
        );
      },
    );
  });
}
