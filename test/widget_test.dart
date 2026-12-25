import 'package:flutter_test/flutter_test.dart';
import 'package:photofit/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('PhotoFit renders home screen and toggles English/Malayalam',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const PhotoFitApp());
    await tester.pumpAndSettle();

    expect(find.text('Exam Photos Resizer'), findsOneWidget);
    expect(find.text('1. Choose Exam / Criteria'), findsOneWidget);
    expect(find.text('Convert & Preview'), findsOneWidget);

    // Toggle to Malayalam.
    await tester.tap(find.text('മല'), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(find.text('1. പരീക്ഷ / ക്രൈറ്റീരിയ തിരഞ്ഞെടുക്കുക'), findsOneWidget);
    expect(find.text('കൺവെർട്ട് & പ്രിവ്യൂ കാണുക'), findsOneWidget);
  });
}
