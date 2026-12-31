import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tamanina/core/content/hadith_library.dart';
import 'package:tamanina/features/zakat/data/zakat.dart';
import 'package:tamanina/features/zakat/ui/screens/zakat_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(rootBundle.clear);

  Zakat of(double owned, {double owing = 0, double price = 100}) =>
      Zakat(goldPrice: price, owned: owned, owing: owing);

  test('is a fortieth once wealth reaches the value of 85 grams', () {
    expect(of(0).threshold, 8500);
    expect((of(8499.99).isDue, of(8499.99).amount), (false, 0));
    expect((of(8500).isDue, of(8500).amount), (true, 212.5));
    expect(of(100000).amount, 2500);
  });

  test('takes debts off first', () {
    expect(of(10000, owing: 2000).isDue, isFalse);
    expect(of(20000, owing: 10000).amount, 250);
    expect(of(100, owing: 500).net, 0);
  });

  test('says nothing before the price of gold is known', () {
    expect(of(100000, price: 0).isDue, isFalse);
  });

  test('reads amounts in any digits', () {
    expect(Zakat.parse('1,250.5'), 1250.5);
    expect(Zakat.parse('١٬٢٥٠٫٥'), 1250.5);
    expect(Zakat.parse('۴۵'), 45);
    expect(Zakat.parse(''), 0);
    expect(Zakat.parse('1.2.3'), 0);
    expect(Zakat.format(1250.5), '1,250.5');
  });

  testWidgets('the screen follows what is typed', (tester) async {
    tester.view
      ..physicalSize = const Size(400, 2600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(HadithLibrary.load);
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('ar'),
        supportedLocales: [Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: ZakatScreen(),
      ),
    );
    Future<void> type(String label, String text) async {
      await tester.enterText(find.widgetWithText(TextField, label), text);
      await tester.pump();
    }

    expect(find.textContaining('اكتب سعر الذهب أولًا'), findsOneWidget);
    await type('سعر جرام الذهب اليوم', '100');
    expect(find.textContaining('لم يبلغ مالك النصاب'), findsOneWidget);
    await type('النقود والمدّخرات', '20000');
    expect(find.text('500'), findsOneWidget);
    await type('ديون عليك', '15000');
    expect(find.textContaining('لم يبلغ مالك النصاب'), findsOneWidget);

    await type('المقدار عن الفرد', '35');
    await type('عدد أفراد الأسرة', '4');
    expect(find.text('140'), findsOneWidget);
  });
}
