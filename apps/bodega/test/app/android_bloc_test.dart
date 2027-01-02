// AndroidBloc over a mocked repository (android-support AN2, AN5, AN9, AN12).

import 'dart:async';

import 'package:bodega/app/bloc/android/android_bloc.dart';
import 'package:bodega/domain/entities/android_live.dart';
import 'package:bodega/domain/entities/android_problem.dart';
import 'package:bodega/domain/entities/android_status.dart';
import 'package:bodega/domain/entities/android_step.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/repository/android_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

class _MockAndroid extends Mock implements AndroidRepository {}

const _none = AndroidStatus(
  newEngine: '0.1.0',
  android: '17',
  download: 1,
  disk: 1,
  googleDownload: 1,
  googleDisk: 1,
);
final _here = _none.copyWith(engine: '0.1.0', image: true);

void main() {
  late _MockAndroid repository;
  late AndroidBloc bloc;

  setUpAll(() => registerFallbackValue((AndroidStep _, double? _) {}));
  setUp(() {
    repository = _MockAndroid();
    bloc = AndroidBloc(repository);
    when(repository.status).thenAnswer((_) async => right(_none));
    when(repository.live).thenAnswer((_) async => right(const AndroidLive()));
    when(() => repository.setGoogle(any(), any()))
        .thenAnswer((_) async => right(unit));
    when(() => repository.installApp(any(), any()))
        .thenAnswer((_) async => right(unit));
  });
  tearDown(() => bloc.close());

  Future<AndroidState> settle() async {
    await pumpEventQueue();
    return bloc.state;
  }

  void installing(
    Future<Either<AppError, Unit>> Function(AndroidProgress) run,
  ) => when(() => repository.install(any(), google: any(named: 'google')))
      .thenAnswer(
        (call) => run(call.positionalArguments.first as AndroidProgress),
      );

  test('an install shows its steps, and Google Play goes only if asked '
      '(AN12)', () async {
    final done = Completer<Either<AppError, Unit>>();
    installing((progress) {
      progress(AndroidStep.downloadingAndroid, 0.5);
      return done.future;
    });
    bloc.add(const AndroidEvent.install());
    var state = await settle();
    expect((state.step, state.fraction), (AndroidStep.downloadingAndroid, 0.5));

    // One thing at a time.
    bloc.add(const AndroidEvent.remove(everything: true));
    await settle();
    verifyNever(() => repository.remove(everything: any(named: 'everything')));

    when(repository.status).thenAnswer((_) async => right(_here));
    done.complete(right(unit));
    state = await settle();
    expect(state.step, isNull);
    expect(state.status, _here);
    verifyNever(() => repository.setGoogle(any(), any()));

    installing((_) async => right(unit));
    bloc.add(const AndroidEvent.install(google: true));
    await settle();
    verify(() => repository.setGoogle(true, any())).called(1);
  });

  test('a cancelled install is no error, and does not go on to Google Play '
      '(AN2)', () async {
    installing((_) async => left(const AppError.cancelled()));
    bloc.add(const AndroidEvent.install(google: true));
    final state = await settle();
    expect(state.error, isNull);
    expect(state.step, isNull);
    verifyNever(() => repository.setGoogle(any(), any()));
  });

  test('a failure stays until the next try', () async {
    installing((_) async => left(const AppError.notEnoughSpace(2, 1)));
    bloc.add(const AndroidEvent.install());
    expect((await settle()).error, const AppError.notEnoughSpace(2, 1));
    bloc.add(const AndroidEvent.load());
    expect((await settle()).error, const AppError.notEnoughSpace(2, 1));
    installing((_) async => right(unit));
    bloc.add(const AndroidEvent.install());
    expect((await settle()).error, isNull);
  });

  test('apps go one after another, up to the first that fails (AN5)', () async {
    when(repository.status).thenAnswer((_) async => right(_here));
    const bad = AppError.android(AndroidProblem.only32);
    when(() => repository.installApp('/b.apk', any()))
        .thenAnswer((_) async => left(bad));
    bloc.add(const AndroidEvent.addApps(['/a.apk', '/b.apk', '/c.apk']));
    final state = await settle();
    expect((state.added, state.error), (1, bad));
    verifyNever(() => repository.installApp('/c.apk', any()));
  });

  test('an app dropped with no Android here says so (AN5)', () async {
    bloc.add(const AndroidEvent.addApps(['/a.apk']));
    expect(
      (await settle()).error,
      const AppError.android(AndroidProblem.notInstalled),
    );
    verifyNever(() => repository.installApp(any(), any()));
  });

  test('what the user asked shows while Android starts, whatever the engine '
      'says before (AN19)', () async {
    final going = Completer<Either<AppError, Unit>>();
    when(() => repository.choose('a.b', language: any(named: 'language')))
        .thenAnswer((_) => going.future);
    bloc
      ..add(const AndroidEvent.choose('a.b'))
      ..add(const AndroidEvent.look());
    var live = (await settle()).live;
    expect((live.place, live.power), ('a.b', AndroidPower.starting));

    const shown = AndroidLive(
      power: AndroidPower.running,
      place: 'a.b',
      screen: '/s',
    );
    when(repository.live).thenAnswer((_) async => right(shown));
    going.complete(right(unit));
    live = (await settle()).live;
    expect(live, shown);
    // One that does not answer changes nothing.
    when(repository.live)
        .thenAnswer((_) async => left(const AppError.cancelled()));
    bloc.add(const AndroidEvent.look());
    expect((await settle()).live, shown);
  });

  test('an app that cannot open says why, and what shows is the engine\'s '
      'word', () async {
    const bad = AppError.android(AndroidProblem.other);
    when(() => repository.choose('a.b', language: any(named: 'language')))
        .thenAnswer((_) async => left(bad));
    bloc.add(const AndroidEvent.choose('a.b'));
    final state = await settle();
    expect((state.error, state.live), (bad, const AndroidLive()));
  });
}
