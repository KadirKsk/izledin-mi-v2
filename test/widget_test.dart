
import 'package:flutter_test/flutter_test.dart';
import 'package:izledin_mi_v2/main.dart';

void main() {
  testWidgets('İzledin mi uygulaması açılıyor', (WidgetTester tester) async {
    await tester.pumpWidget(const IzledinMiApp());

    expect(find.text('İzledin mi?'), findsOneWidget);
    expect(find.text('Filmler'), findsOneWidget);
    expect(find.text('Diziler'), findsOneWidget);
  });
}
