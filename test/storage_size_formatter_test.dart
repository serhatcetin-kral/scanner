import 'package:document_scanner/utils/storage_size_formatter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('uses decimal boundaries and one decimal place', () {
    expect(formatStorageSize(0, 'en'), '0 B');
    expect(formatStorageSize(999, 'en'), '999 B');
    expect(formatStorageSize(1000, 'en'), '1.0 KB');
    expect(formatStorageSize(1500, 'en'), '1.5 KB');
    expect(formatStorageSize(999999, 'en'), '1,000.0 KB');
    expect(formatStorageSize(1000000, 'en'), '1.0 MB');
    expect(formatStorageSize(1500000, 'en'), '1.5 MB');
    expect(formatStorageSize(999999999, 'en'), '1,000.0 MB');
    expect(formatStorageSize(1000000000, 'en'), '1.0 GB');
    expect(formatStorageSize(1500000000, 'en'), '1.5 GB');
  });

  test('uses the selected locale for decimal and grouping separators', () {
    expect(formatStorageSize(1500, 'tr'), '1,5 KB');
    expect(formatStorageSize(1500000, 'tr'), '1,5 MB');
    expect(formatStorageSize(1500000000, 'tr'), '1,5 GB');
    expect(formatStorageSize(1234500000000, 'tr'), '1.234,5 GB');
  });
}
