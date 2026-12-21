import 'package:citycalls_customer/storefront/store_theme.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every festival the admin can schedule has a built-in look', () {
    for (final id in [
      'christmas',
      'newyear',
      'sankranti',
      'republicday',
      'holi',
      'eid',
      'independenceday',
      'rakhi',
      'janmashtami',
      'ganesh',
      'onam',
      'navratri',
      'diwali',
    ]) {
      final theme = StoreThemes.byId(id);
      expect(theme, isNotNull, reason: id);
      expect(theme!.festive, isTrue, reason: id);
      expect(theme.effects, isNotEmpty, reason: id);
    }
  });

  test('Lohri and Sankranti switch on by themselves in mid January', () {
    expect(StoreThemes.festiveOn(DateTime(2027, 1, 14))?.id, 'sankranti');
    expect(StoreThemes.festiveOn(DateTime(2027, 1, 20)), isNull);
    expect(StoreThemes.festiveOn(DateTime(2027, 1, 26))?.id, 'republicday');
  });

  test('strip effects stay out of the address and search area', () {
    expect(FestiveEffect.garland.isBand, isTrue);
    expect(FestiveEffect.diyas.isBand, isTrue);
    expect(FestiveEffect.tricolor.isBand, isTrue);
    expect(FestiveEffect.fireworks.isBand, isFalse);
    expect(FestiveEffect.kites.isBand, isFalse);
  });

  test('Independence Day flies kites over the tricolour', () {
    expect(StoreThemes.independenceDay.effects,
        [FestiveEffect.tricolor, FestiveEffect.kites]);
  });
}
