# NAS Home

App Flutter para monitorar e operar um servidor doméstico.

Mostra status de hardware e serviços, atualização de containers e módulos de Seerr e Lidarr.

## Stack

- Flutter e Dart
- flutter_bloc
- Clean Architecture
- GetIt, Dio, Freezed
- Testes com flutter_test, mocktail e bloc_test

## Arquitetura

```
lib/core/          # tema e injeção de dependência
lib/data/          # datasources e repositories
lib/domain/        # entities e usecases
lib/presentation/  # pages, BLoCs e widgets
```

A tela dispara um evento. O BLoC chama o caso de uso. O caso de uso chama o repositório. O repositório fala com a API.

## Rodar

```bash
flutter pub get
flutter run
```

O endereço do servidor e o token ficam na tela de configurações. Não há valor real neste README.

## Testes

```bash
flutter test
```

Os testes não acessam rede nem disco de verdade. O repositório é mockado com mocktail. Os BLoCs são verificados com bloc_test.

## Documentação interna

O arquivo `docs/ANALISE-E-PLANO.md` descreve a operação do servidor. Ele não deve ser usado como material público de portfólio enquanto o repositório estiver aberto.
