import 'package:flutter_test/flutter_test.dart';
import 'package:bharat_business_saathi/main.dart';

void main() {
  testWidgets('login screen renders with mobile and email sign-in modes', (tester) async {
    await tester.pumpWidget(const BharatBusinessSaathiApp());

    expect(find.text('BHARAT BUSINESS SAATHI'), findsOneWidget);
    expect(find.text('मोबाइल OTP'), findsOneWidget);
    expect(find.text('ईमेल'), findsOneWidget);
    expect(find.text('OTP भेजें'), findsOneWidget);
  });
}
