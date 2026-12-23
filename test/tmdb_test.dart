import 'package:flutter_test/flutter_test.dart';
import 'package:reelbeli/services/tmdb.dart';

void main() {
  final movie = {'id': 1, 'title': 'Dune', 'release_date': '2021-10-22'};
  test('Matches year and title, rejects remakes and duplicates', () {
    expect(matchTmdb([movie], ' DUNE ', '2021', false), movie);
    expect(matchTmdb([movie], 'Dune', '1984', false), isNull);
    expect(matchTmdb([movie, movie], 'Dune', '2021', false), isNull);
    expect(matchTmdb([movie], 'Dune', '2021', true), isNull);
  });
  test('Series match on original name and first air year', () {
    final series = {
      'id': 2,
      'name': 'Example',
      'original_name': 'Ejemplo',
      'first_air_date': '2020-03-04',
    };
    expect(matchTmdb([series], 'Ejemplo', '2020', true), series);
    expect(matchTmdb([series], 'Example', '2021', true), isNull);
  });
}
