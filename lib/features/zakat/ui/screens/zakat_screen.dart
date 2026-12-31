// Hallmark · screen: zakat calculator · existing Tamanina visual system
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/widgets/hadith_card.dart';
import '../../../../core/widgets/section_title.dart';
import '../../../../core/widgets/tamanina_ui.dart';
import '../../../../core/widgets/verse_card.dart';
import '../../../home/ui/widgets/home_visuals.dart';
import '../../data/zakat.dart';

/// Works out the zakat on savings, and zakat al-Fitr for a household. Nothing
/// typed here is stored.
class ZakatScreen extends StatefulWidget {
  const ZakatScreen({super.key});

  @override
  State<ZakatScreen> createState() => _ZakatScreenState();
}

enum _Field { goldPrice, money, metals, goods, debts, perPerson, people }

class _ZakatScreenState extends State<ZakatScreen> {
  final _values = {
    for (final field in _Field.values) field: TextEditingController(),
  };

  @override
  void initState() {
    super.initState();
    for (final controller in _values.values) {
      controller.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final controller in _values.values) {
      controller.dispose();
    }
    super.dispose();
  }

  double _amount(_Field field) => Zakat.parse(_values[field]!.text);

  @override
  Widget build(BuildContext context) {
    final zakat = Zakat(
      goldPrice: _amount(_Field.goldPrice),
      owned:
          _amount(_Field.money) +
          _amount(_Field.metals) +
          _amount(_Field.goods),
      owing: _amount(_Field.debts),
    );
    final fitr = _amount(_Field.perPerson) * _amount(_Field.people);
    const gap = SizedBox(height: 22);
    return Scaffold(
      appBar: AppBar(
        title: Text(appText(context, 'حاسبة الزكاة', 'Zakat calculator')),
      ),
      body: SafeArea(
        top: false,
        child: ContentFrame(
          maxWidth: 640,
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              _Result(zakat: zakat),
              const SizedBox(height: 14),
              _panel([
                _field(
                  _Field.goldPrice,
                  appText(
                    context,
                    'سعر جرام الذهب اليوم',
                    'Price of a gram of gold today',
                  ),
                  helper: appText(
                    context,
                    'تعتمد دار الإفتاء المصرية عيار 21. اكتب سعر العيار الذي تفتي به بلدك.',
                    'Egypt’s Dar al-Ifta goes by 21 karat. Use the karat your country’s fatwa goes by.',
                  ),
                ),
                _field(
                  _Field.money,
                  appText(context, 'النقود والمدّخرات', 'Cash and savings'),
                ),
                _field(
                  _Field.metals,
                  appText(
                    context,
                    'قيمة الذهب والفضة للادخار',
                    'Value of gold and silver savings',
                  ),
                ),
                _field(
                  _Field.goods,
                  appText(
                    context,
                    'قيمة بضاعة التجارة',
                    'Value of trade goods',
                  ),
                ),
                _field(
                  _Field.debts,
                  appText(context, 'ديون عليك', 'Debts you owe'),
                ),
              ]),
              const SizedBox(height: 10),
              _note(
                context,
                appText(
                  context,
                  'تجب الزكاة إذا بلغ المال قيمة 85 جرامًا من الذهب ومرّ عليه عام هجري كامل. اختلف العلماء في حُليّ المرأة التي تلبسها، فاسأل دار الإفتاء عنها وعن أي حالة خاصة. لا يُحفظ شيء مما تكتبه هنا.',
                  'Zakat is due when wealth reaches the value of 85 grams of gold and a full Hijri year has passed. Scholars differ on jewellery a woman wears, so ask a fatwa authority about it and about any special case. Nothing you type here is stored.',
                ),
              ),
              gap,
              SectionTitle(
                appText(context, 'زكاة الفطر', 'Zakat al-Fitr'),
                trailing: fitr > 0 ? Zakat.format(fitr) : null,
              ),
              _panel([
                _field(
                  _Field.perPerson,
                  appText(
                    context,
                    'المقدار عن الفرد',
                    'Amount for each person',
                  ),
                  helper: appText(
                    context,
                    'تعلنه دار الإفتاء في بلدك كل عام.',
                    'Your local fatwa authority announces it each year.',
                  ),
                ),
                _field(
                  _Field.people,
                  appText(context, 'عدد أفراد الأسرة', 'People in the family'),
                  whole: true,
                ),
              ]),
              gap,
              const VerseCard(surah: 9, ayah: 103),
              const SizedBox(height: 12),
              const HadithCard('abudawud-1573'),
              const SizedBox(height: 10),
              const HadithCard('4520'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _panel(List<Widget> fields) => HomePanel(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 18, 14, 16),
      child: Column(spacing: 16, children: fields),
    ),
  );

  Widget _field(
    _Field field,
    String label, {
    String? helper,
    bool whole = false,
  }) => TextField(
    controller: _values[field],
    keyboardType: TextInputType.numberWithOptions(decimal: !whole),
    textInputAction: TextInputAction.next,
    inputFormatters: [
      FilteringTextInputFormatter.allow(
        RegExp(whole ? '[0-9٠-٩۰-۹]' : '[0-9٠-٩۰-۹.,٫٬]'),
      ),
      LengthLimitingTextInputFormatter(whole ? 3 : 15),
    ],
    decoration: InputDecoration(
      labelText: label,
      helperText: helper,
      helperMaxLines: 4,
    ),
  );

  Widget _note(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: Text(
      text,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: HomePalette.of(context).muted,
        height: 1.6,
      ),
    ),
  );
}

class _Result extends StatelessWidget {
  const _Result({required this.zakat});

  final Zakat zakat;

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    final ready = zakat.threshold > 0;
    final threshold = Zakat.format(zakat.threshold);
    return HomePanel(
      radius: 22,
      background: HomePalette.deepGreen,
      border: HomePalette.gold.withValues(alpha: .28),
      artwork: const Opacity(
        opacity: .5,
        child: HomeArt('assets/images/home_horizon.webp'),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
        child: Semantics(
          liveRegion: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                appText(context, 'زكاة مالك', 'Your zakat'),
                style: type.bodyMedium?.copyWith(color: HomePalette.mist),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  Zakat.format(zakat.amount),
                  style: type.displaySmall?.copyWith(
                    color: zakat.isDue
                        ? HomePalette.goldLight
                        : HomePalette.ivory,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                !ready
                    ? appText(
                        context,
                        'اكتب سعر الذهب أولًا لنعرف النصاب.',
                        'Enter the price of gold first, to find the threshold.',
                      )
                    : zakat.isDue
                    ? appText(
                        context,
                        'ربع العشر (2.5%) من ${Zakat.format(zakat.net)}. النصاب $threshold.',
                        '2.5% of ${Zakat.format(zakat.net)}. The threshold is $threshold.',
                      )
                    : appText(
                        context,
                        'لم يبلغ مالك النصاب، وهو $threshold.',
                        'Your wealth is below the threshold of $threshold.',
                      ),
                style: type.bodyMedium?.copyWith(
                  color: HomePalette.ivory,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
