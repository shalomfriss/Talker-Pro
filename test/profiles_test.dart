import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speakeasy/app/providers.dart';
import 'package:speakeasy/core/data/in_memory_app_repository.dart';
import 'package:speakeasy/core/security/pin.dart';
import 'package:speakeasy/core/speech/fake_speech_service.dart';

Future<ProviderContainer> _container() async {
  final repo = InMemoryAppRepository();
  await repo.ensureSeeded();
  final activeId = await repo.getActiveProfileId();
  final c = ProviderContainer(overrides: [
    appRepositoryProvider.overrideWithValue(repo),
    speechServiceProvider.overrideWithValue(FakeSpeechService()),
    initialProfileIdProvider.overrideWithValue(activeId),
  ]);
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('AT12: a new profile gets its own isolated, seeded vocabulary', () async {
    final c = await _container();
    final repo = c.read(appRepositoryProvider) as InMemoryAppRepository;
    final controller = c.read(profilesControllerProvider);

    final defaultId = await repo.getActiveProfileId();
    final alexId = await controller.addProfile('Alex');
    expect(alexId, isNot(defaultId));

    // Alex has their own core board with the 15 seeded words.
    final alexCore = (await repo.getBoards(alexId)).firstWhere((b) => b.isCore);
    expect(alexCore.tiles, hasLength(15));

    // Editing Alex's first tile does not change the default profile's tile.
    final edited = alexCore.tiles.first.copyWith(label: 'HELLO', spokenText: 'hello');
    await repo.upsertTile(edited);

    final alexAfter = (await repo.getBoards(alexId)).firstWhere((b) => b.isCore);
    final defaultCore =
        (await repo.getBoards(defaultId)).firstWhere((b) => b.isCore);
    expect(alexAfter.tiles.first.label, 'HELLO');
    expect(defaultCore.tiles.first.label, 'I'); // untouched
  });

  test('AT13: setting a caregiver PIN stores a verifiable hash', () async {
    final c = await _container();
    final repo = c.read(appRepositoryProvider) as InMemoryAppRepository;
    final controller = c.read(profilesControllerProvider);
    final id = await repo.getActiveProfileId();

    await controller.setPin(id, '1357');
    final p = await repo.getProfile(id);
    expect(p!.hasCaregiverPin, isTrue);
    expect(CaregiverPin.verify('1357', p.caregiverPinHash), isTrue);
    expect(CaregiverPin.verify('0000', p.caregiverPinHash), isFalse);

    // Clearing removes it.
    await controller.setPin(id, null);
    final cleared = await repo.getProfile(id);
    expect(cleared!.hasCaregiverPin, isFalse);
  });

  test('deleting the only profile is refused; a second can be deleted',
      () async {
    final c = await _container();
    final repo = c.read(appRepositoryProvider) as InMemoryAppRepository;
    final controller = c.read(profilesControllerProvider);

    final onlyId = await repo.getActiveProfileId();
    await controller.delete(onlyId);
    expect(await repo.getProfiles(), hasLength(1)); // kept

    final second = await controller.addProfile('Second');
    await controller.delete(second);
    expect((await repo.getProfiles()).map((p) => p.id), isNot(contains(second)));
  });
}
