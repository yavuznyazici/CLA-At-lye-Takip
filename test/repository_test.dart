import 'dart:io';

import 'package:atolye_gunluk/core/validators.dart';
import 'package:atolye_gunluk/data/photo_store.dart';
import 'package:atolye_gunluk/models/record.dart';
import 'package:atolye_gunluk/report/report_data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'support.dart';

void main() {
  late TestEnvironment env;

  setUp(() async => env = await TestEnvironment.create());
  tearDown(() async => env.dispose());

  group('A. yeni arıza kaydı', () {
    test('Crest Var ve Crest Yok ile kaydedilir', () async {
      final a = await env.addFault(equipment: 'FLU13');
      final b = await env.addFault(
        equipment: 'FLU14',
        crest: CrestStatus.absent,
      );
      expect((await env.repository.find(a))!.crest, CrestStatus.present);
      expect((await env.repository.find(b))!.crest, CrestStatus.absent);
      final faults = await env.repository.openFaults();
      expect(faults, hasLength(2));
      expect(faults.first.recordDate, '2026-12-01');
      expect(faults.first.location, 'Park Alanı A');
    });

    test('Crest seçilmeden kayıt oluşmaz', () async {
      await expectLater(
        env.repository.addFault(
          equipment: 'FLU13',
          description: 'x',
          location: 'A',
          crest: null,
        ),
        throwsA(
          isA<ValidationException>().having(
            (e) => e.message,
            'mesaj',
            contains('CREST'),
          ),
        ),
      );
      expect(await env.repository.openFaults(), isEmpty);
    });

    test('zorunlu alanlar boşken kayıt oluşmaz', () async {
      Future<void> add({
        String equipment = 'FLU13',
        String description = 'x',
        String location = 'A',
      }) => env.repository.addFault(
        equipment: equipment,
        description: description,
        location: location,
        crest: CrestStatus.present,
      );
      expect(() => add(equipment: ''), throwsA(isA<ValidationException>()));
      expect(() => add(equipment: 'FL'), throwsA(isA<ValidationException>()));
      expect(() => add(description: '  '), throwsA(isA<ValidationException>()));
      expect(() => add(location: ' '), throwsA(isA<ValidationException>()));
      expect(await env.repository.openFaults(), isEmpty);
    });

    test('ekipman adı doğrulaması ve ipucu metni', () {
      expect(Validators.equipment(''), contains('Uzun isim yaz Örn: FLU13'));
      expect(Validators.equipment('  ab '), 'Uzun isim yaz Örn: FLU13');
      expect(Validators.equipment('abc'), isNull);
      expect(Validators.equipment('FLU13'), isNull);
      expect(Validators.crest(null), isNotNull);
      expect(Validators.crest(CrestStatus.absent), isNull);
    });

    test('bekleyen iş açıklaması zorunludur', () async {
      expect(
        () => env.repository.addPendingJob(' '),
        throwsA(isA<ValidationException>()),
      );
      final id = await env.repository.addPendingJob('Yağ değişimi');
      expect((await env.repository.pendingJobs()).single.id, id);
    });
  });

  group('B. düzenleme', () {
    test('kimlik korunur, kopya oluşmaz, Crest güncellenir', () async {
      final id = await env.addFault();
      final before = (await env.repository.find(id))!;
      await env.repository.update(
        id,
        title: 'FLU14',
        description: 'Lastik patlak',
        location: 'B Hangarı',
        crest: CrestStatus.absent,
        recordDate: '2026-11-28',
        photo: before.photo,
      );
      final faults = await env.repository.openFaults();
      expect(faults, hasLength(1));
      final after = faults.single;
      expect(after.id, id);
      expect(after.title, 'FLU14');
      expect(after.description, 'Lastik patlak');
      expect(after.location, 'B Hangarı');
      expect(after.crest, CrestStatus.absent);
      expect(after.recordDate, '2026-11-28');
      expect(after.createdAt, before.createdAt);
    });

    test('düzenlemede Crest yine zorunludur', () async {
      final id = await env.addFault();
      expect(
        () => env.repository.update(
          id,
          title: 'FLU13',
          description: 'x',
          location: 'A',
          crest: null,
        ),
        throwsA(isA<ValidationException>()),
      );
    });
  });

  group('C. tamamlama', () {
    test('arıza tamamlananlara geçer, tarih kaydedilir', () async {
      final id = await env.addFault();
      await env.repository.complete(id);
      expect(await env.repository.openFaults(), isEmpty);
      final done = (await env.repository.completedJobs()).single;
      expect(done.id, id);
      expect(done.completedDate, '2026-12-01');
      expect(done.completedAt, DateTime(2026, 12, 1, 9).toIso8601String());
      expect(done.title, 'FLU13');
      expect(done.description, 'Hidrolik kaçağı');
      expect(done.crest, CrestStatus.present);
      expect(done.typeName, 'completed');
    });

    test('bekleyen iş tamamlananlara geçer, yeniden açılabilir', () async {
      final id = await env.repository.addPendingJob('Yağ değişimi');
      await env.repository.complete(id);
      expect(await env.repository.pendingJobs(), isEmpty);
      expect((await env.repository.completedJobs()).single.id, id);
      await env.repository.reopen(id);
      expect((await env.repository.pendingJobs()).single.id, id);
      expect(await env.repository.completedJobs(), isEmpty);
    });

    test('doğrudan tamamlanan iş eklenir', () async {
      await env.repository.addCompletedJob('Fren ayarı');
      final job = (await env.repository.completedJobs()).single;
      expect(job.completedDate, '2026-12-01');
      expect(job.completedAt, isNotNull);
    });
  });

  group('D. sıralama', () {
    Future<List<String>> pending() async => [
      for (final j in await env.repository.pendingJobs()) j.description,
    ];

    test('yukarı/aşağı taşıma doğru çalışır ve kalıcıdır', () async {
      final a = await env.repository.addPendingJob('A');
      final b = await env.repository.addPendingJob('B');
      final c = await env.repository.addPendingJob('C');
      expect(await pending(), ['A', 'B', 'C']);

      expect(await env.repository.move(c, -1), isTrue);
      expect(await pending(), ['A', 'C', 'B']);
      expect(await env.repository.move(a, 1), isTrue);
      expect(await pending(), ['C', 'A', 'B']);

      await env.restartApp();
      expect(await pending(), ['C', 'A', 'B']);
      expect(b, isNot(a));
    });

    test('liste başında yukarı, sonunda aşağı taşınmaz', () async {
      final a = await env.repository.addPendingJob('A');
      final b = await env.repository.addPendingJob('B');
      expect(await env.repository.move(a, -1), isFalse);
      expect(await env.repository.move(b, 1), isFalse);
      expect(await pending(), ['A', 'B']);
    });

    test('taşıma yalnızca kendi kategorisinde çalışır', () async {
      final fault1 = await env.addFault(equipment: 'FLU11');
      final fault2 = await env.addFault(equipment: 'FLU22');
      final job = await env.repository.addPendingJob('İş');
      final note = await env.repository.addNote(description: 'Not');
      final done = await env.repository.addCompletedJob('Bitti');

      // Yeni arıza en üsttedir.
      expect((await env.repository.openFaults()).map((f) => f.id), [
        fault2,
        fault1,
      ]);
      await env.repository.move(fault2, 1);
      expect((await env.repository.openFaults()).map((f) => f.id), [
        fault1,
        fault2,
      ]);

      expect((await env.repository.pendingJobs()).single.id, job);
      expect((await env.repository.notes()).single.id, note);
      expect((await env.repository.completedJobs()).single.id, done);
      expect(
        (await env.repository.find(job))!.kind,
        RecordKind.task,
        reason: 'sıralama kategori değiştirmez',
      );
      expect(await env.repository.move(job, 1), isFalse);
    });

    test('arıza, not ve tamamlanan sıralaması yeniden açılışta korunur', () async {
      final f1 = await env.addFault(equipment: 'AAA1');
      final f2 = await env.addFault(equipment: 'BBB2');
      final f3 = await env.addFault(equipment: 'CCC3');
      // Yeni arıza en üste eklenir: [f3, f2, f1]
      await env.repository.move(f1, -1);
      await env.repository.move(f1, -1);
      final n1 = await env.repository.addNote(description: 'bir');
      final n2 = await env.repository.addNote(description: 'iki');
      await env.repository.move(n2, 1);
      final d1 = await env.repository.addCompletedJob('d1');
      final d2 = await env.repository.addCompletedJob('d2');
      await env.repository.move(d2, 1);

      List<int> ids(List<Record> r) => [for (final x in r) x.id];
      final faults = ids(await env.repository.openFaults());
      final notes = ids(await env.repository.notes());
      final done = ids(await env.repository.completedJobs());
      expect(faults, [f1, f3, f2]);
      expect(f2, isNot(f3));
      expect(notes, [n1, n2]);
      expect(done, [d1, d2]);

      await env.restartApp();
      expect(ids(await env.repository.openFaults()), faults);
      expect(ids(await env.repository.notes()), notes);
      expect(ids(await env.repository.completedJobs()), done);
    });

    test('sürükleyerek sıralama (reorder) kaydedilir', () async {
      final a = await env.repository.addPendingJob('A');
      final b = await env.repository.addPendingJob('B');
      final c = await env.repository.addPendingJob('C');
      await env.repository.reorder([c, a, b]);
      await env.restartApp();
      expect(await pending(), ['C', 'A', 'B']);
      await env.repository.addPendingJob('D');
      expect((await env.repository.pendingJobs()).last.description, 'D');
    });

    test('rapor sırası ana ekran sırasıyla aynıdır', () async {
      final a = await env.addFault(equipment: 'AAA1');
      await env.addFault(equipment: 'BBB2');
      await env.repository.move(a, -1);
      final order = [
        for (final f in await env.repository.openFaults()) f.title,
      ];
      final report = ReportData.fromSnapshot(
        await env.repository.snapshot('2026-12-01'),
      );
      expect([for (final f in report.faults) f.equipment], order);
    });
  });

  group('E. çöp kutusu', () {
    test('silinen kayıt çöp kutusunda görünür, kategoriye geri döner', () async {
      final fault = await env.addFault();
      final job = await env.repository.addPendingJob('İş');
      final note = await env.repository.addNote(description: 'Not');
      final done = await env.repository.addCompletedJob('Bitti');
      for (final id in [fault, job, note, done]) {
        await env.repository.delete(id);
      }
      expect(await env.repository.openFaults(), isEmpty);
      expect(await env.repository.pendingJobs(), isEmpty);
      expect(await env.repository.notes(), isEmpty);
      expect(await env.repository.completedJobs(), isEmpty);

      final trash = await env.repository.deletedRecords();
      expect(trash.map((r) => r.typeName).toSet(), {
        'fault',
        'pending',
        'note',
        'completed',
      });
      expect(trash.every((r) => r.createdAt.isNotEmpty), isTrue);

      for (final id in [fault, job, note, done]) {
        await env.repository.restore(id);
      }
      expect((await env.repository.openFaults()).single.id, fault);
      expect((await env.repository.pendingJobs()).single.id, job);
      expect((await env.repository.notes()).single.id, note);
      expect((await env.repository.completedJobs()).single.id, done);
      expect(await env.repository.deletedRecords(), isEmpty);
    });

    test('silme kalıcı değildir; kayıt veritabanında durur', () async {
      final id = await env.addFault();
      await env.repository.delete(id);
      final row = await env.repository.find(id);
      expect(row, isNotNull);
      expect(row!.deletedAt, isNotNull);
      expect((await env.repository.find(id))!.crest, CrestStatus.present);
    });

    test('kalıcı silme yalnızca çöp kutusundakiler için çalışır', () async {
      final id = await env.addFault();
      await expectLater(env.repository.purge(id), throwsA(isA<StateError>()));
      await env.repository.delete(id);
      await env.repository.purge(id);
      expect(await env.repository.find(id), isNull);
      expect(await env.repository.deletedRecords(), isEmpty);
      final events = await env.repository.events();
      expect(events.first.type.name, 'purged');
    });

    test('kalıcı silme geçmiş günlerin arşivini bozmaz', () async {
      final id = await env.addFault();
      env.now = DateTime(2026, 12, 3, 8);
      await env.restartApp();
      await env.repository.delete(id);
      await env.repository.purge(id);
      final past = await env.repository.snapshot('2026-12-02');
      expect(past.openFaults.single.title, 'FLU13');
      expect((await env.repository.snapshot('2026-12-03')).openFaults, isEmpty);
    });

    test('kalıcı silme fotoğraf adını döndürür', () async {
      final id = await env.repository.addNote(description: 'x', photo: 'a.jpg');
      await env.repository.delete(id);
      expect(await env.repository.purge(id), 'a.jpg');
      expect(await env.repository.isPhotoReferenced('a.jpg'), isFalse);
    });
  });

  group('F. arşiv ve rapor kapsamı', () {
    test('açık arıza gün atlamalarında devam eder, geçmiş bozulmaz', () async {
      final id = await env.addFault();
      await env.repository.addPendingJob('Yağ değişimi');
      env.now = DateTime(2026, 12, 4, 8);
      await env.restartApp();

      expect(await env.repository.openFaults(), hasLength(1));
      for (final day in ['2026-12-01', '2026-12-02', '2026-12-03']) {
        final snapshot = await env.repository.snapshot(day);
        expect(snapshot.openFaults.single.title, 'FLU13', reason: day);
        expect(snapshot.pending, hasLength(1), reason: day);
      }

      await env.repository.complete(id);
      expect(
        (await env.repository.snapshot('2026-12-02')).openFaults,
        hasLength(1),
      );
      expect((await env.repository.snapshot('2026-12-02')).done, isEmpty);
      final today = await env.repository.snapshot('2026-12-04');
      expect(today.openFaults, isEmpty);
      expect(today.done.single.recordId, id);
    });

    test('önceki gün tamamlananlar arşive taşınır, aktif listeden çıkar', () async {
      final fault = await env.addFault();
      final job = await env.repository.addPendingJob('İş');
      await env.repository.complete(fault);
      await env.repository.complete(job);
      expect(await env.repository.completedJobs(), hasLength(2));
      expect((await env.repository.find(fault))!.archived, isFalse);

      env.now = DateTime(2026, 12, 2, 8);
      await env.restartApp();
      expect(await env.repository.completedJobs(), isEmpty);
      expect((await env.repository.find(fault))!.archived, isTrue);

      // Kayıtlar silinmedi: arşivde duruyor.
      final yesterday = await env.repository.snapshot('2026-12-01');
      expect(yesterday.done, hasLength(2));
      final days = await env.repository.archiveDays();
      expect(days.firstWhere((d) => d.day == '2026-12-01').done, 2);

      // Bugünün raporuna yalnızca bugün tamamlananlar girer.
      final today = await env.repository.snapshot('2026-12-02');
      expect(today.done, isEmpty);
      final report = ReportData.fromSnapshot(today);
      expect(report.done, isEmpty);

      await env.repository.complete(
        await env.repository.addPendingJob('Bugünkü'),
      );
      expect(
        ReportData.fromSnapshot(await env.repository.snapshot('2026-12-02')).done,
        ['Bugünkü'],
      );
      expect(await env.repository.completedJobs(), hasLength(1));
    });

    test('gün içinde tamamlanan kayıt aktif listede kalır', () async {
      final id = await env.repository.addPendingJob('İş');
      await env.repository.complete(id);
      env.now = DateTime(2026, 12, 1, 23, 59);
      await env.repository.syncIfDayChanged();
      expect(await env.repository.completedJobs(), hasLength(1));
    });

    test('sonradan düzenleme ve silme geçmiş günleri değiştirmez', () async {
      final id = await env.addFault();
      env.now = DateTime(2026, 12, 2, 8);
      await env.repository.update(
        id,
        title: 'YENİ AD',
        description: 'x',
        location: 'Y',
        crest: CrestStatus.absent,
      );
      await env.repository.delete(id);

      final past = await env.repository.snapshot('2026-12-01');
      expect(past.openFaults.single.title, 'FLU13');
      expect(past.openFaults.single.crest, CrestStatus.present);
      expect((await env.repository.snapshot('2026-12-02')).openFaults, isEmpty);
    });

    test('geçmiş tarihli iş o günün arşivine yazılır ve arşivdedir', () async {
      final id = await env.repository.addCompletedJob(
        'Dünkü iş',
        completedDate: '2026-11-30',
      );
      expect((await env.repository.snapshot('2026-11-30')).done, hasLength(1));
      expect((await env.repository.snapshot('2026-12-01')).done, isEmpty);
      expect(await env.repository.completedJobs(), isEmpty);
      expect((await env.repository.find(id))!.archived, isTrue);
      expect(
        (await env.repository.find(id))!.completedAt,
        startsWith('2026-11-30T'),
      );

      await env.repository.delete(id);
      expect((await env.repository.snapshot('2026-11-30')).done, isEmpty);
      await env.repository.restore(id);
      expect((await env.repository.snapshot('2026-11-30')).done, hasLength(1));
    });

    test('ileri tarihli tamamlanan iş reddedilir', () async {
      expect(
        () => env.repository.addCompletedJob('x', completedDate: '2026-12-02'),
        throwsA(isA<ValidationException>()),
      );
    });

    test('telefon tarihi geriye alınırsa eski arşiv silinmez', () async {
      final id = await env.addFault();
      env.now = DateTime(2026, 12, 10, 8);
      await env.restartApp();
      await env.repository.complete(id);

      env.now = DateTime(2026, 12, 3, 8);
      await env.restartApp();
      await env.repository.addPendingJob('yeni');
      final old = await env.repository.snapshot('2026-12-01');
      expect(old.openFaults, hasLength(1));
      env.now = DateTime(2026, 12, 10, 9);
      await env.restartApp();
      expect(
        (await env.repository.snapshot('2026-12-03')).openFaults,
        hasLength(1),
      );
    });
  });

  group('G. rapor verisi', () {
    test('kişisel notlar rapora girmez', () async {
      await env.addFault();
      await env.repository.addNote(
        title: 'GİZLİ NOT',
        description: 'gizli açıklama',
      );
      final snapshot = await env.repository.snapshot('2026-12-01');
      final report = ReportData.fromSnapshot(snapshot);
      final text = [
        for (final f in report.faults) '${f.equipment} ${f.description}',
        ...report.done,
        ...report.pending,
      ].join(' ');
      expect(text.toLowerCase().contains('gizli'), isFalse);
      expect(report.faults.single.meta, 'Park Alanı A · 01.12.2026 · Crest Var');
      expect(report.faults.single.crest, CrestStatus.present);
    });

    test('tamamlanan arızada ekipman başlığı ve açıklama gösterilir', () async {
      final id = await env.addFault();
      await env.repository.complete(id);
      final report = ReportData.fromSnapshot(
        await env.repository.snapshot('2026-12-01'),
      );
      expect(report.done.single, 'FLU13: Hidrolik kaçağı');
      expect(report.faults, isEmpty);
    });

    test('Crest bilgisi arşiv kopyasında korunur', () async {
      await env.addFault(crest: CrestStatus.absent);
      env.now = DateTime(2026, 12, 3, 8);
      await env.restartApp();
      final entry = (await env.repository.snapshot('2026-12-02')).openFaults;
      expect(entry.single.crest, CrestStatus.absent);
    });
  });

  group('H. kişisel notlar', () {
    test('açıklama zorunlu, başlık isteğe bağlıdır', () async {
      expect(
        () => env.repository.addNote(description: '  '),
        throwsA(isA<ValidationException>()),
      );
      final id = await env.repository.addNote(description: 'Sadece metin');
      final note = (await env.repository.find(id))!;
      expect(note.title, isEmpty);
      expect(note.label, 'Sadece metin');
    });

    test('fotoğraf kopyalanır; asıl dosya silinse de kalır', () async {
      final source = File(p.join(env.directory.path, 'galeri.jpg'));
      await source.writeAsBytes([1, 2, 3, 4]);
      final store = PhotoStore(Directory(p.join(env.directory.path, 'photos')));
      final name = await store.import(source.path);
      final note = await env.repository.addNote(
        description: 'Foto',
        photo: name,
      );
      await source.delete();
      await env.restartApp();

      final saved = await env.repository.find(note);
      expect(await store.file(saved!.photo!).readAsBytes(), [1, 2, 3, 4]);
      expect(await env.repository.isPhotoReferenced(name), isTrue);
      expect(await env.repository.isPhotoReferenced('yok.jpg'), isFalse);
    });

    test('fotoğraf kaldırılabilir', () async {
      final id = await env.repository.addNote(description: 'x', photo: 'a.jpg');
      await env.repository.update(id, title: '', description: 'x', photo: null);
      expect((await env.repository.find(id))!.photo, isNull);
    });

    test('not rapora girmez ve arşivlenmez', () async {
      await env.repository.addNote(description: 'x');
      final snapshot = await env.repository.snapshot('2026-12-01');
      expect(snapshot.entries, isEmpty);
    });
  });

  test('işlem geçmişi tutulur', () async {
    final id = await env.addFault();
    await env.repository.complete(id);
    final events = await env.repository.events();
    expect(events.map((e) => e.type.name), ['completed', 'created']);
  });
}
