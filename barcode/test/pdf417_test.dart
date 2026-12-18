/*
 * Copyright (C) 2020, David PHAM-VAN <dev.nfet.net@gmail.com>
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

import 'dart:convert';
import 'dart:typed_data';

import 'package:barcode/src/pdf417.dart';
import 'package:barcode/src/pdf417_codewords.dart';
import 'package:test/test.dart';

/// Extracts the 17-module pattern starting at [offset] in [row] as an int.
int _pattern(List<bool> row, int offset) {
  var v = 0;
  for (var i = 0; i < 17; i++) {
    v = (v << 1) | (row[offset + i] ? 1 : 0);
  }
  return v;
}

/// Looks up the codeword value whose pattern in cluster [table] is [pattern].
int _codewordValue(int table, int pattern) {
  final value = codewords[table].indexOf(pattern);
  expect(
    value,
    greaterThanOrEqualTo(0),
    reason: 'pattern is not a valid cluster-$table codeword',
  );
  return value;
}

void main() {
  test('Barcode PDF417 row indicators follow ISO/IEC 15438', () {
    // Row counts not divisible by 3 exercise the left row indicator bug:
    // (rows - 3) ~/ 3 == (rows - 1) ~/ 3 only when rows % 3 == 0.
    final rowCountsSeen = <int>{};

    for (final securityLevel in [
      Pdf417SecurityLevel.level1,
      Pdf417SecurityLevel.level2,
      Pdf417SecurityLevel.level3,
    ]) {
      for (var len = 1; len <= 60; len += 7) {
        final data = 'abcdefgh-0123456789' * 4;
        final bc = BarcodePDF417(securityLevel, 4, 154 / 36);
        final matrix = bc.convert(
          Uint8List.fromList(utf8.encode(data.substring(0, len))),
        );

        final rows = matrix.height;
        final columns = (matrix.width - 1) ~/ 17 - 4;
        final pixels = matrix.pixels.toList();
        rowCountsSeen.add(rows);

        for (var r = 0; r < rows; r++) {
          final row = pixels.sublist(r * matrix.width, (r + 1) * matrix.width);
          final table = r % 3;

          // Left indicator is the codeword after the start pattern; right
          // indicator is the codeword before the 18-module stop pattern.
          final left = _codewordValue(table, _pattern(row, 17));
          final right = _codewordValue(table, _pattern(row, matrix.width - 35));

          late int expectedLeftX;
          late int expectedRightX;
          switch (table) {
            case 0:
              expectedLeftX = (rows - 1) ~/ 3;
              expectedRightX = columns - 1;
              break;
            case 1:
              expectedLeftX = securityLevel.index * 3 + (rows - 1) % 3;
              expectedRightX = (rows - 1) ~/ 3;
              break;
            case 2:
              expectedLeftX = columns - 1;
              expectedRightX = securityLevel.index * 3 + (rows - 1) % 3;
              break;
          }

          expect(
            left,
            equals(30 * (r ~/ 3) + expectedLeftX),
            reason:
                'left row indicator of row $r '
                '($rows rows, $columns columns, $securityLevel)',
          );
          expect(
            right,
            equals(30 * (r ~/ 3) + expectedRightX),
            reason:
                'right row indicator of row $r '
                '($rows rows, $columns columns, $securityLevel)',
          );
        }
      }
    }

    expect(
      rowCountsSeen.where((r) => r % 3 != 0),
      isNotEmpty,
      reason: 'test data must cover row counts not divisible by 3',
    );
  });
}
