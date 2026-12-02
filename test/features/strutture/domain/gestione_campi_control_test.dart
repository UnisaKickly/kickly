// Test di GestioneCampiControl (KCK-313, decisione A dei PM): il Control
// delega a CampoRepository le letture di disponibilita' e tariffa che
// servono a UC_PAR_1 (passi 2 e 3), senza verificare il ruolo di Gestore.
//
// Non corrispondono a un test case della TCS: li hanno chiesti i PM con la
// decisione A. CampoRepository e' un mock mocktail; dati di test fittizi.
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/core/errors/app_exception.dart';
import 'package:kickly/features/strutture/domain/campo_repository.dart';
import 'package:kickly/features/strutture/domain/gestione_campi_control.dart';
import 'package:mocktail/mocktail.dart';

class MockCampoRepository extends Mock implements CampoRepository {}

void main() {
  // Campo fittizio usato in tutti i test.
  const campoId = '20200000-0000-4000-8000-000000000201';

  late MockCampoRepository campoRepository;
  late GestioneCampiControl control;

  setUp(() {
    campoRepository = MockCampoRepository();
    control = GestioneCampiControl(campoRepository: campoRepository);
  });

  group('getDisponibilita', () {
    test('restituisce gli orari letti da CampoRepository', () async {
      when(() => campoRepository.getDisponibilita(campoId))
          .thenAnswer((_) async => 'lun-dom 09:00-23:00');

      expect(await control.getDisponibilita(campoId), 'lun-dom 09:00-23:00');
      verify(() => campoRepository.getDisponibilita(campoId)).called(1);
      verifyNoMoreInteractions(campoRepository);
    });

    test('restituisce null se il campo non esiste', () async {
      when(() => campoRepository.getDisponibilita(campoId))
          .thenAnswer((_) async => null);

      expect(await control.getDisponibilita(campoId), isNull);
    });

    test('propaga gli errori del repository', () async {
      when(() => campoRepository.getDisponibilita(campoId))
          .thenThrow(AppException.network());

      await expectLater(
        control.getDisponibilita(campoId),
        throwsA(isA<AppException>().having((e) => e.code, 'code', 'network')),
      );
    });
  });

  group('getTariffa', () {
    test('restituisce la tariffa letta da CampoRepository', () async {
      when(() => campoRepository.getTariffa(campoId))
          .thenAnswer((_) async => 60.0);

      expect(await control.getTariffa(campoId), 60.0);
      verify(() => campoRepository.getTariffa(campoId)).called(1);
      verifyNoMoreInteractions(campoRepository);
    });

    test('restituisce null se il campo non esiste', () async {
      when(() => campoRepository.getTariffa(campoId))
          .thenAnswer((_) async => null);

      expect(await control.getTariffa(campoId), isNull);
    });

    test('propaga gli errori del repository', () async {
      when(() => campoRepository.getTariffa(campoId))
          .thenThrow(AppException.network());

      await expectLater(
        control.getTariffa(campoId),
        throwsA(isA<AppException>().having((e) => e.code, 'code', 'network')),
      );
    });
  });
}
