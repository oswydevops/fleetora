import 'package:flutter_test/flutter_test.dart';

import 'package:fleetora/main.dart';

void main() {
  testWidgets('La app abre en la Bienvenida', (tester) async {
    await tester.pumpWidget(const FleetoraApp());
    expect(find.text('FLEETORA'), findsOneWidget);
    expect(find.text('Tengo un código de activación'), findsOneWidget);
  });
}
