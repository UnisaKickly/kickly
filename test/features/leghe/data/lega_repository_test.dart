import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/core/errors/app_exception.dart';
import 'package:kickly/features/leghe/data/in_memory_lega_repository.dart';
import 'package:kickly/features/leghe/data/supabase_lega_repository.dart';
import 'package:kickly/features/leghe/domain/gestione_adesione_control.dart';
import 'package:kickly/features/leghe/domain/lega.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _RestServer {
  late final HttpServer _server;

  String get url => 'http://${_server.address.host}:${_server.port}';

  Future<void> start(Future<void> Function(HttpRequest request) handler) async {
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server.listen(handler);
  }

  Future<void> respond(HttpRequest request, int statusCode, Object body) async {
    request.response
      ..statusCode = statusCode
      ..headers.contentType = ContentType.json
      ..write(jsonEncode(body));
    await request.response.close();
  }

  Future<void> close() => _server.close(force: true);
}

Future<T> _withLegaSupabase<T>(
  Future<T> Function(SupabaseLegaRepository repository) body,
  Future<void> Function(HttpRequest request) handler,
) async {
  final server = _RestServer();
  await server.start(handler);
  try {
    return await HttpOverrides.runZoned(() async {
      final client = SupabaseClient(server.url, 'test-anon-key');
      return body(SupabaseLegaRepository(client));
    });
  } finally {
    await server.close();
  }
}

void main() {
  Lega lega({
    String id = '',
    String nome = 'Lega del Giovedi',
    String privacy = PrivacyLega.privata,
    String? codiceInvito = 'INVITO-TEST',
    DateTime? scadenzaCodiceInvito,
  }) {
    return Lega(
      id: id,
      nome: nome,
      tipologiaMatch: TipologiaMatch.cinqueVsCinque,
      privacy: privacy,
      codiceInvito: codiceInvito,
      scadenzaCodiceInvito:
          scadenzaCodiceInvito ?? DateTime.utc(2026, 11, 27, 20),
    );
  }

  Future<Object?> erroreAdesione(String codiceErrore) {
    return _withLegaSupabase<Object?>(
      (repository) => repository
          .uniscitiConCodice('ABC23456', 'giocatore-1')
          .then<Object?>((_) => null, onError: (Object error) => error),
      (request) => _RestServer().respond(request, 400, {
        'code': codiceErrore,
        'message': 'errore invito di test',
        'details': null,
        'hint': null,
      }),
    );
  }

  test(
    'crea una lega e associa il creatore come membro e amministratore',
    () async {
      final repository = InMemoryLegaRepository();

      final created = await repository.createLega(lega(), 'giocatore-1');

      expect(created.id, '00000000-0000-4000-8000-000000000001');
      expect(await repository.findById(created.id), same(created));
      expect(await repository.findByGiocatore('giocatore-1'), [created]);
    },
  );

  test('InMemory uniscitiConCodice normalizza e aggiunge il membro', () async {
    final adesso = DateTime.utc(2026, 11, 24, 10);
    final repository = InMemoryLegaRepository(orologio: () => adesso);
    final created = await repository.createLega(
      lega(
        codiceInvito: 'ABC23456',
        scadenzaCodiceInvito: adesso.add(const Duration(days: 7)),
      ),
      'giocatore-1',
    );

    final aderita = await repository.uniscitiConCodice(
      ' abc23456 ',
      'giocatore-2',
    );

    expect(aderita, same(created));
    expect(await repository.findMembri(created.id), [
      'giocatore-1',
      'giocatore-2',
    ]);
  });

  test('InMemory uniscitiConCodice rifiuta codice scaduto', () async {
    final adesso = DateTime.utc(2026, 11, 24, 10);
    final repository = InMemoryLegaRepository(orologio: () => adesso);
    await repository.createLega(
      lega(
        codiceInvito: 'ABC23456',
        scadenzaCodiceInvito: adesso.subtract(const Duration(seconds: 1)),
      ),
      'giocatore-1',
    );

    await expectLater(
      repository.uniscitiConCodice('ABC23456', 'giocatore-2'),
      throwsA(isA<CodiceInvitoScadutoException>()),
    );
    expect(await repository.findByGiocatore('giocatore-2'), isEmpty);
  });

  test('InMemory uniscitiConCodice rifiuta codice malformato', () async {
    final repository = InMemoryLegaRepository();

    await expectLater(
      repository.uniscitiConCodice('AIO23456', 'giocatore-2'),
      throwsA(isA<CodiceInvitoNonValidoException>()),
    );
  });

  test('InMemory uniscitiConCodice rifiuta membri già presenti', () async {
    // Orologio fisso: la scadenza di default di lega() e' una data assoluta e
    // con l'orologio di sistema il test diventa rosso quando passa.
    final adesso = DateTime.utc(2026, 11, 24, 10);
    final repository = InMemoryLegaRepository(orologio: () => adesso);
    final created = await repository.createLega(
      lega(codiceInvito: 'ABC23456'),
      'giocatore-1',
    );

    await expectLater(
      repository.uniscitiConCodice('ABC23456', 'giocatore-1'),
      throwsA(isA<GiocatoreGiaMembroException>()),
    );
    expect(await repository.findMembri(created.id), ['giocatore-1']);
  });

  test('persiste passivamente codice invito e scadenza', () async {
    final repository = InMemoryLegaRepository();
    final expiration = DateTime.utc(2026, 12, 1, 20);
    final source = lega(
      codiceInvito: 'CODICE-CONTROL',
      scadenzaCodiceInvito: expiration,
    );

    final created = await repository.createLega(source, 'giocatore-1');
    final found = await repository.findByCodiceInvito('CODICE-CONTROL');

    expect(created.codiceInvito, 'CODICE-CONTROL');
    expect(created.scadenzaCodiceInvito, expiration);
    expect(found, same(created));
  });

  test('normalizza il nome per il controllo di unicità', () async {
    final repository = InMemoryLegaRepository();
    await repository.createLega(lega(nome: '  Champions Giovedi  '), 'g1');

    expect(await repository.existsByNome('champions giovedi'), isTrue);
    expect(
      () => repository.createLega(lega(nome: 'CHAMPIONS GIOVEDI'), 'g2'),
      throwsA(
        isA<AppException>().having((error) => error.code, 'code', '23505'),
      ),
    );
  });

  test('aggiorna dettagli e codice senza generarlo', () async {
    final repository = InMemoryLegaRepository();
    final created = await repository.createLega(lega(), 'g1');
    final updated = lega(
      id: created.id,
      nome: 'Lega aggiornata',
      codiceInvito: 'NUOVO-CODICE',
    );

    final saved = await repository.updateLega(updated);

    expect(saved, same(updated));
    expect(await repository.findById(created.id), same(updated));
  });

  test('trova le leghe pubbliche e quelle del giocatore', () async {
    final repository = InMemoryLegaRepository();
    final publicLeague = await repository.createLega(
      lega(nome: 'Pubblica', privacy: PrivacyLega.pubblica),
      'g1',
    );
    final privateLeague = await repository.createLega(
      lega(nome: 'Privata', codiceInvito: 'PRIVATE'),
      'g2',
    );
    await repository.aggiungiMembro(publicLeague.id, 'g2');

    expect(await repository.findPubbliche(), [publicLeague]);
    expect(await repository.findByGiocatore('g2'), [
      publicLeague,
      privateLeague,
    ]);
  });

  test('aggiunge un membro e lo promuove ad amministratore', () async {
    final repository = InMemoryLegaRepository();
    final created = await repository.createLega(lega(), 'g1');

    await repository.aggiungiMembro(created.id, 'g2');
    await repository.promuoviAdAdmin(created.id, 'g2');
    await repository.rimuoviMembro(created.id, 'g1');

    expect(await repository.findByGiocatore('g1'), isEmpty);
    expect(await repository.findByGiocatore('g2'), [created]);
  });

  test('blocca la rimozione dell ultimo amministratore', () async {
    final repository = InMemoryLegaRepository();
    final created = await repository.createLega(lega(), 'g1');

    expect(
      () => repository.rimuoviMembro(created.id, 'g1'),
      throwsA(
        isA<AppException>()
            .having((error) => error.code, 'code', '23514')
            .having(
              (error) => error.message,
              'message',
              'Nomina un altro amministratore prima di uscire.',
            ),
      ),
    );
  });

  test('non promuove un giocatore che non è membro', () async {
    final repository = InMemoryLegaRepository();
    final created = await repository.createLega(lega(), 'g1');

    expect(
      () => repository.promuoviAdAdmin(created.id, 'g2'),
      throwsA(
        isA<AppException>().having((error) => error.code, 'code', '23503'),
      ),
    );
  });

  test('isAmministratore distingue amministratori e membri', () async {
    final repository = InMemoryLegaRepository();
    final created = await repository.createLega(lega(), 'giocatore-1');
    await repository.aggiungiMembro(created.id, 'giocatore-2');

    expect(
      await repository.isAmministratore(created.id, 'giocatore-1'),
      isTrue,
    );
    expect(
      await repository.isAmministratore(created.id, 'giocatore-2'),
      isFalse,
    );
    expect(await repository.isAmministratore('lega-assente', 'x'), isFalse);
  });

  test('findMembri restituisce i membri della lega', () async {
    final repository = InMemoryLegaRepository();
    final created = await repository.createLega(lega(), 'g1');
    await repository.aggiungiMembro(created.id, 'g2');

    expect(await repository.findMembri(created.id), ['g1', 'g2']);
    expect(await repository.findMembri('lega-assente'), isEmpty);
  });

  test('Supabase findMembri legge membro_lega', () async {
    var path = '';
    var query = '';
    final result = await _withLegaSupabase(
      (repository) => repository.findMembri('lega-1'),
      (request) async {
        path = request.uri.path;
        query = request.uri.query;
        await _RestServer().respond(request, 200, [
          {'giocatore_id': 'giocatore-1'},
          {'giocatore_id': 'giocatore-2'},
        ]);
      },
    );

    expect(path, '/rest/v1/membro_lega');
    expect(query, contains('lega_id=eq.lega-1'));
    expect(query, contains('select=giocatore_id'));
    expect(result, ['giocatore-1', 'giocatore-2']);
  });

  test('findMembriConRuolo restituisce nome, cognome e ruolo', () async {
    final repository = InMemoryLegaRepository(
      anagrafica: {
        'g1': (nome: 'Marco', cognome: 'Verdi'),
        'g2': (nome: 'Anna', cognome: 'Bianchi'),
      },
    );
    final created = await repository.createLega(lega(), 'g1');
    await repository.aggiungiMembro(created.id, 'g2');

    expect(await repository.findMembriConRuolo(created.id), [
      (
        idGiocatore: 'g2',
        nome: 'Anna',
        cognome: 'Bianchi',
        amministratore: false,
      ),
      (
        idGiocatore: 'g1',
        nome: 'Marco',
        cognome: 'Verdi',
        amministratore: true,
      ),
    ]);
    expect(await repository.findMembriConRuolo('lega-assente'), isEmpty);
  });

  test('Supabase findMembriConRuolo chiama la RPC membri_lega', () async {
    var path = '';
    var body = '';
    final result = await _withLegaSupabase(
      (repository) => repository.findMembriConRuolo('lega-1'),
      (request) async {
        path = request.uri.path;
        body = await utf8.decoder.bind(request).join();
        await _RestServer().respond(request, 200, [
          {
            'giocatore_id': 'giocatore-1',
            'nome': 'Marco',
            'cognome': 'Verdi',
            'amministratore': true,
          },
        ]);
      },
    );

    expect(path, '/rest/v1/rpc/membri_lega');
    expect(jsonDecode(body), {'p_lega_id': 'lega-1'});
    expect(result, [
      (
        idGiocatore: 'giocatore-1',
        nome: 'Marco',
        cognome: 'Verdi',
        amministratore: true,
      ),
    ]);
  });

  test('Supabase isAmministratore legge amministratore_lega', () async {
    var path = '';
    var query = '';
    final result = await _withLegaSupabase(
      (repository) => repository.isAmministratore('lega-1', 'giocatore-1'),
      (request) async {
        path = request.uri.path;
        query = request.uri.query;
        await _RestServer().respond(request, 200, {
          'giocatore_id': 'giocatore-1',
        });
      },
    );

    expect(path, '/rest/v1/amministratore_lega');
    expect(query, contains('lega_id=eq.lega-1'));
    expect(query, contains('giocatore_id=eq.giocatore-1'));
    expect(result, isTrue);
  });

  test('Supabase createLega invoca la RPC e mappa la risposta', () async {
    final source = lega(id: 'ignored-by-rpc');
    final response = lega(id: 'lega-rpc-id').toJson();
    var method = '';
    var path = '';
    final result = await _withLegaSupabase(
      (repository) => repository.createLega(source, 'giocatore-1'),
      (request) async {
        method = request.method;
        path = request.uri.path;
        await _RestServer().respond(request, 200, response);
      },
    );

    expect(method, 'POST');
    expect(path, '/rest/v1/rpc/crea_lega');
    expect(result.id, 'lega-rpc-id');
    expect(result.codiceInvito, 'INVITO-TEST');
  });

  test('Supabase uniscitiConCodice invoca RPC con il solo codice', () async {
    final response = lega(id: 'lega-invitata').toJson();
    var method = '';
    var path = '';
    var parameters = <String, dynamic>{};
    final result = await _withLegaSupabase(
      (repository) => repository.uniscitiConCodice('ABC23456', 'giocatore-1'),
      (request) async {
        method = request.method;
        path = request.uri.path;
        final body = await utf8.decoder.bind(request).join();
        parameters = Map<String, dynamic>.from(jsonDecode(body) as Map);
        await _RestServer().respond(request, 200, response);
      },
    );

    expect(method, 'POST');
    expect(path, '/rest/v1/rpc/unisciti_lega_con_codice');
    expect(parameters, {'p_codice_invito': 'ABC23456'});
    expect(result.id, 'lega-invitata');
  });

  test('Supabase uniscitiConCodice traduce KCK01', () async {
    final error = await erroreAdesione('KCK01');

    expect(error, isA<CodiceInvitoNonValidoException>());
  });

  test('Supabase uniscitiConCodice traduce KCK02', () async {
    final error = await erroreAdesione('KCK02');

    expect(error, isA<CodiceInvitoScadutoException>());
  });

  test('Supabase uniscitiConCodice traduce KCK03', () async {
    final error = await erroreAdesione('KCK03');

    expect(error, isA<GiocatoreGiaMembroException>());
  });

  test('Supabase uniscitiConCodice traduce 28000 in errore permesso', () async {
    final error = await erroreAdesione('28000');

    expect(
      error,
      isA<AppException>().having(
        (exception) => exception.code,
        'code',
        'permission',
      ),
    );
  });

  test('Supabase inoltra gli altri errori al traduttore condiviso', () async {
    final error = await erroreAdesione('23505');

    expect(
      error,
      isA<AppException>().having(
        (exception) => exception.code,
        'code',
        '23505',
      ),
    );
  });

  test('Supabase existsByNome filtra con ilike e normalizza in Dart', () async {
    var query = '';
    final result = await _withLegaSupabase(
      (repository) => repository.existsByNome('  Lega 100%  '),
      (request) async {
        query = request.uri.query;
        await _RestServer().respond(request, 200, [
          {'nome': 'Lega 100%'},
          {'nome': 'Lega 100X'},
        ]);
      },
    );

    expect(query, contains('ilike'));
    expect(result, isTrue);
  });

  test('Supabase traduce 23505 in AppException.database', () async {
    final result = await _withLegaSupabase<Object?>(
      (repository) => repository
          .createLega(lega(), 'giocatore-1')
          .then<Object?>((_) => null, onError: (Object error) => error),
      (request) => _RestServer().respond(request, 409, {
        'code': '23505',
        'message': 'duplicate league name',
        'details': 'lega_nome_unico_idx',
        'hint': null,
      }),
    );

    expect(result, isA<AppException>());
    expect((result as AppException).code, '23505');
  });

  test('Supabase traduce 23514 in AppException.database', () async {
    final result = await _withLegaSupabase<Object?>(
      (repository) => repository
          .rimuoviMembro('lega-1', 'giocatore-1')
          .then((_) => null, onError: (Object error) => error),
      (request) async {
        if (request.uri.path.endsWith('/amministratore_lega')) {
          if (request.uri.query.contains('giocatore_id')) {
            await _RestServer().respond(request, 200, [
              {'giocatore_id': 'giocatore-1'},
            ]);
          } else if (request.method == 'GET') {
            await _RestServer().respond(request, 200, [
              {'giocatore_id': 'giocatore-1'},
              {'giocatore_id': 'giocatore-2'},
            ]);
          } else {
            await _RestServer().respond(request, 409, {
              'code': '23514',
              'message': 'last administrator',
              'details': 'constraint',
              'hint': null,
            });
          }
        } else {
          await _RestServer().respond(request, 200, []);
        }
      },
    );

    expect(result, isA<AppException>());
    expect((result as AppException).code, '23514');
  });

  // KCK-226: con la RLS una DELETE non permessa tocca 0 righe senza errore;
  // il repository deve segnalarla come errore di permesso (decisione dei PM).
  group('Supabase rimuoviMembro con RLS', () {
    /// Simula il database: [admin] dice se il giocatore e' amministratore,
    /// [righeCancellate] e' la risposta di ogni DELETE per tabella.
    Future<void> Function(HttpRequest) server(
      List<String> chiamate,
      List<String> prefer, {
      required bool admin,
      required Map<String, List<Object>> righeCancellate,
    }) {
      return (request) async {
        final tabella = request.uri.pathSegments.last;
        chiamate.add('${request.method} $tabella');
        if (request.method == 'DELETE') {
          prefer.add(request.headers.value('prefer') ?? '');
          await _RestServer().respond(request, 200, righeCancellate[tabella]!);
        } else if (request.uri.query.contains('giocatore_id=eq.')) {
          // _isAdmin: filtra per giocatore.
          await _RestServer().respond(request, 200, [
            if (admin) {'giocatore_id': 'giocatore-1'},
          ]);
        } else {
          // _adminCount: due amministratori, quindi la rimozione e' ammessa.
          await _RestServer().respond(request, 200, [
            {'giocatore_id': 'giocatore-1'},
            {'giocatore_id': 'giocatore-2'},
          ]);
        }
      };
    }

    test(
      'una DELETE su membro_lega che tocca 0 righe lancia permission',
      () async {
        final chiamate = <String>[];
        final result = await _withLegaSupabase<Object?>(
          (repository) => repository
              .rimuoviMembro('lega-1', 'giocatore-1')
              .then<Object?>((_) => null, onError: (Object error) => error),
          server(
            chiamate,
            <String>[],
            admin: false,
            righeCancellate: {'membro_lega': <Object>[]},
          ),
        );

        expect(result, isA<AppException>());
        expect((result as AppException).code, 'permission');
        expect(chiamate.last, 'DELETE membro_lega');
      },
    );

    test('una DELETE che rimuove la riga termina senza errori', () async {
      final chiamate = <String>[];
      final prefer = <String>[];
      await _withLegaSupabase(
        (repository) => repository.rimuoviMembro('lega-1', 'giocatore-1'),
        server(
          chiamate,
          prefer,
          admin: true,
          righeCancellate: {
            'amministratore_lega': [
              {'giocatore_id': 'giocatore-1'},
            ],
            'membro_lega': [
              {'giocatore_id': 'giocatore-1'},
            ],
          },
        ),
      );

      expect(chiamate.where((c) => c.startsWith('DELETE')), [
        'DELETE amministratore_lega',
        'DELETE membro_lega',
      ]);
      expect(prefer, everyElement(contains('return=representation')));
    });

    test(
      'se non si puo togliere l amministratore non si cancella il membro',
      () async {
        final chiamate = <String>[];
        final result = await _withLegaSupabase<Object?>(
          (repository) => repository
              .rimuoviMembro('lega-1', 'giocatore-1')
              .then<Object?>((_) => null, onError: (Object error) => error),
          server(
            chiamate,
            <String>[],
            admin: true,
            righeCancellate: {
              'amministratore_lega': <Object>[],
              'membro_lega': [
                {'giocatore_id': 'giocatore-1'},
              ],
            },
          ),
        );

        expect(result, isA<AppException>());
        expect((result as AppException).code, 'permission');
        expect(chiamate, isNot(contains('DELETE membro_lega')));
      },
    );
  });
}
