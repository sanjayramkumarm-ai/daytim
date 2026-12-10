import 'package:flutter_test/flutter_test.dart';
import 'package:daytim/models/models.dart';

void main() {
  test('yearly countdown never goes negative', () {
    final c = Countdown(id: '1', title: 'Birthday', date: DateTime.now().subtract(const Duration(days: 1)), repeatYearly: true);
    expect(c.daysLeft >= 0, true);
  });
}
