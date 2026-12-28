import 'package:flutter_test/flutter_test.dart';
import 'package:navalha/main.dart';

void main() {
  testWidgets('home mostra a marca e as barbearias seed', (tester) async {
    await tester.pumpWidget(const NavalhaApp());
    await tester.pump();
    expect(find.text('NAVALHA'), findsOneWidget);
    expect(find.text('Barbearia do Zé'), findsOneWidget);
  });
}
