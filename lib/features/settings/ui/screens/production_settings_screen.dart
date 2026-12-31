import 'package:easy_localization/easy_localization.dart'
    show BuildContextEasyLocalizationExtension;
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/services/app_update_service.dart';
import '../../../../core/services/home_widgets_service.dart';
import '../../../../core/services/service_locator.dart';
import '../../../../core/settings/settings_cubit.dart';
import '../../../../core/settings/settings_repository.dart';
import '../../../../core/widgets/tamanina_ui.dart';
import '../widgets/packs_sheet.dart';

class ProductionSettingsScreen extends StatelessWidget {
  const ProductionSettingsScreen({super.key, this.embedded = false});

  final bool embedded;

  Future<void> _showHomeWidgets(BuildContext context) async {
    final android = Theme.of(context).platform == TargetPlatform.android;
    if (android && sl.isRegistered<HomeWidgetsService>()) {
      final selected = await showAppSheet<HomeWidgetKind>(
        context,
        (sheetContext) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppSheetHeading(
                horizontalPadding: 4,
                title: appText(
                  context,
                  'ويدجت الشاشة الرئيسية',
                  'Home-screen widgets',
                ),
              ),
              AppActionGroup(
                children: [
                  for (final (kind, icon, (ar, en), (arUse, enUse)) in const [
                    (
                      HomeWidgetKind.prayer,
                      Icons.schedule_outlined,
                      ('مواقيت الصلاة', 'Prayer times'),
                      (
                        'الصلاة القادمة والوقت المتبقي ومواقيت اليوم',
                        "The next prayer, the time left and today's times",
                      ),
                    ),
                    (
                      HomeWidgetKind.streak,
                      Icons.local_fire_department_outlined,
                      ('ثباتي', 'My streak'),
                      (
                        'عدد أيام ثباتك وعلامات هذا الأسبوع',
                        'Your days of worship and this week at a glance',
                      ),
                    ),
                    (
                      HomeWidgetKind.dhikr,
                      Icons.auto_stories_outlined,
                      ('لحظة للذِّكر', 'Moment of dhikr'),
                      (
                        'ذِكر يتجدّد كل أربع ساعات',
                        'A remembrance that changes every four hours',
                      ),
                    ),
                    (
                      HomeWidgetKind.tasbeeh,
                      Icons.fingerprint_rounded,
                      ('السبحة', 'Tasbeeh'),
                      (
                        'عدد تسبيحك في الدورة الحالية',
                        'Your count in the current round',
                      ),
                    ),
                  ])
                    ListTile(
                      leading: Icon(
                        icon,
                        color: Theme.of(context).colorScheme.secondary,
                      ),
                      title: Text(appText(context, ar, en)),
                      subtitle: Text(appText(context, arUse, enUse)),
                      trailing: const Icon(Icons.add_rounded),
                      onTap: () => Navigator.pop(sheetContext, kind),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
      if (selected == null || !context.mounted) return;
      if (await sl<HomeWidgetsService>().requestAndroidPin(selected)) return;
    }
    if (!context.mounted) return;
    await showAppPrompt(
      context,
      icon: platformIcon(
        context,
        Icons.widgets_outlined,
        CupertinoIcons.square_grid_2x2,
      ),
      title: appText(context, 'ويدجت الشاشة الرئيسية', 'Home-screen widgets'),
      body: android
          ? appText(
              context,
              'اضغط مطولًا على الشاشة الرئيسية، ثم افتح الويدجت واختر طمأنينة.',
              'Touch and hold the Home Screen, open Widgets and choose Tamanina.',
            )
          : appText(
              context,
              'اضغط مطولًا على الشاشة الرئيسية. اختر «تعديل» ثم «إضافة ويدجت»، وابحث عن طمأنينة. مرّر لاختيار المواقيت أو ثباتي أو الذِّكر أو السبحة. ولعرض الصلاة القادمة على شاشة القفل، اضغط عليها مطولًا ثم «تخصيص».',
              'Touch and hold the Home Screen. Tap Edit, then Add Widget, and search for Tamanina. Swipe to choose prayer times, your streak, dhikr or tasbeeh. For the next prayer on the Lock Screen, touch and hold it, then Customize.',
            ),
      action: appText(context, 'تم', 'Done'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final content = ContentFrame(
      child: BlocBuilder<SettingsCubit, SettingsState>(
        builder: (context, state) {
          if (state is SettingsError) {
            return Center(
              child: Text(
                appText(
                  context,
                  'تعذّر تحميل الإعدادات.',
                  'Settings could not be loaded.',
                ),
              ),
            );
          }
          if (state is! SettingsLoaded) return const ListSkeleton();
          final cubit = context.read<SettingsCubit>();
          final settings = state.settings;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              _SettingsSection(
                title: appText(
                  context,
                  'المظهر واللغة',
                  'Appearance and language',
                ),
                children: [
                  settingsChoice<ThemeMode>(
                    context,
                    icon: Icons.contrast,
                    title: appText(context, 'المظهر', 'Theme'),
                    current: settings.themeMode,
                    values: ThemeMode.values,
                    label: (mode) => switch (mode) {
                      ThemeMode.system => appText(
                        context,
                        'حسب الجهاز',
                        'System',
                      ),
                      ThemeMode.light => appText(context, 'فاتح', 'Light'),
                      ThemeMode.dark => appText(context, 'داكن', 'Dark'),
                    },
                    optionIcon: (mode) => switch (mode) {
                      ThemeMode.system => Icons.phone_iphone_rounded,
                      ThemeMode.light => Icons.light_mode_outlined,
                      ThemeMode.dark => Icons.dark_mode_outlined,
                    },
                    onSelected: cubit.updateThemeMode,
                  ),
                  settingsChoice<Locale>(
                    context,
                    icon: Icons.language,
                    title: appText(context, 'اللغة', 'Language'),
                    current: Localizations.localeOf(context),
                    values: AppConstants.supportedLocales,
                    label: (locale) =>
                        locale.languageCode == 'ar' ? 'العربية' : 'English',
                    optionTextStyle: (locale) => TextStyle(
                      fontFamily: locale.languageCode == 'ar'
                          ? 'Cairo'
                          : 'Poppins',
                      height: 1.5,
                    ),
                    onSelected: context.setLocale,
                  ),
                  settingsChoice<ArabicFont>(
                    context,
                    icon: Icons.text_fields,
                    title: appText(context, 'الخط العربي', 'Arabic font'),
                    current: settings.arabicFont,
                    values: ArabicFont.values,
                    label: (font) =>
                        appText(context, font.arabicName, font.fontFamily),
                    optionTextStyle: (font) =>
                        TextStyle(fontFamily: font.fontFamily),
                    onSelected: cubit.updateArabicFont,
                  ),
                ],
              ),
              _SettingsSection(
                title: appText(
                  context,
                  'الصلاة والتنبيهات',
                  'Prayer and reminders',
                ),
                children: [
                  ListTile(
                    leading: const Icon(Icons.place_outlined),
                    title: Text(
                      appText(context, 'موقع الصلاة', 'Prayer location'),
                    ),
                    trailing: Icon(appChevron(context)),
                    onTap: () =>
                        Navigator.pushNamed(context, AppRoutes.prayerTimes),
                  ),
                  settingsChoice<PrayerCalculationMethod>(
                    context,
                    icon: Icons.calculate_outlined,
                    title: appText(
                      context,
                      'طريقة حساب المواقيت',
                      'Calculation method',
                    ),
                    current: settings.calculationMethod,
                    values: PrayerCalculationMethod.values,
                    label: (method) =>
                        appText(context, method.arabicName, method.englishName),
                    onSelected: cubit.updateCalculationMethod,
                  ),
                  settingsChoice<Madhab>(
                    context,
                    icon: Icons.schedule_outlined,
                    title: appText(context, 'حساب العصر', 'Asr calculation'),
                    current: settings.madhab,
                    values: Madhab.values,
                    label: (madhab) =>
                        appText(context, madhab.arabicName, madhab.englishName),
                    onSelected: cubit.updateMadhab,
                  ),
                  ListTile(
                    leading: const Icon(Icons.notifications_none),
                    title: Text(
                      appText(
                        context,
                        'إعدادات التنبيهات',
                        'Notification settings',
                      ),
                    ),
                    trailing: Icon(appChevron(context)),
                    onTap: () => Navigator.pushNamed(
                      context,
                      AppRoutes.notificationSettings,
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.download_for_offline_outlined),
                    title: Text(appText(context, 'التحميلات', 'Downloads')),
                    subtitle: Text(
                      appText(
                        context,
                        'المصحف، أصوات الأذان، المساعد على الجهاز',
                        'Mushaf pages, adhan voices, on-device assistant',
                      ),
                    ),
                    trailing: Icon(appChevron(context)),
                    onTap: () => showPacksSheet(context),
                  ),
                  SwitchListTile.adaptive(
                    secondary: const Icon(Icons.vibration),
                    title: Text(
                      appText(
                        context,
                        'اهتزاز أثناء التسبيح والذكر',
                        'Haptics during remembrance',
                      ),
                    ),
                    value: settings.vibrationEnabled,
                    onChanged: cubit.updateVibrationEnabled,
                  ),
                ],
              ),
              _SettingsSection(
                title: appText(context, 'عن طمأنينة', 'About Tamanina'),
                children: [
                  ListTile(
                    leading: const Icon(Icons.info_outline),
                    title: Text(
                      appText(context, 'تحديث التطبيق', 'App update'),
                    ),
                    onTap: () =>
                        AppUpdateService().manualCheckForUpdates(context),
                    subtitle: Text(
                      appText(
                        context,
                        'التحقق من التحديثات',
                        'Check for updates',
                      ),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.widgets_outlined),
                    title: Text(
                      appText(
                        context,
                        'ويدجت الشاشة الرئيسية',
                        'Home-screen widgets',
                      ),
                    ),
                    trailing: Icon(appChevron(context)),
                    onTap: () => _showHomeWidgets(context),
                  ),
                  for (final (label, route) in [
                    (
                      appText(context, 'سياسة الخصوصية', 'Privacy policy'),
                      AppRoutes.privacyPolicy,
                    ),
                    (
                      appText(context, 'شروط الاستخدام', 'Terms of service'),
                      AppRoutes.termsOfService,
                    ),
                  ])
                    ListTile(
                      leading: const Icon(Icons.description_outlined),
                      title: Text(label),
                      trailing: Icon(appChevron(context)),
                      onTap: () => Navigator.pushNamed(context, route),
                    ),
                  ListTile(
                    leading: const Icon(Icons.restore),
                    title: Text(
                      appText(context, 'إعادة ضبط الإعدادات', 'Reset settings'),
                    ),
                    onTap: () async {
                      final reset = await showAppPrompt(
                        context,
                        icon: Icons.restore_rounded,
                        title: appText(
                          context,
                          'استعادة الإعدادات الافتراضية؟',
                          'Restore default settings?',
                        ),
                        body: appText(
                          context,
                          'ستعود اختيارات التنبيهات والموقع والمظهر إلى قيمها الأصلية.',
                          'Notification, location and appearance preferences will return to their original values.',
                        ),
                        action: appText(context, 'استعادة', 'Restore'),
                        cancel: appText(context, 'إلغاء', 'Cancel'),
                        destructive: true,
                      );
                      if (reset == true && context.mounted) {
                        await cubit.resetToDefaults();
                      }
                    },
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
    return embedded
        ? content
        : Scaffold(
            appBar: AppBar(
              title: Text(appText(context, 'الإعدادات', 'Settings')),
            ),
            body: SafeArea(top: false, child: content),
          );
  }
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 6, bottom: 8),
          child: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
        Card(child: Column(children: children)),
      ],
    ),
  );
}

Widget settingsChoice<T>(
  BuildContext context, {
  required IconData icon,
  required String title,
  required T current,
  required Iterable<T> values,
  required String Function(T) label,
  required ValueChanged<T> onSelected,
  IconData Function(T)? optionIcon,
  TextStyle Function(T)? optionTextStyle,
}) => ListTile(
  leading: Icon(icon),
  title: Text(title),
  subtitle: Text(label(current)),
  trailing: Icon(appChevron(context)),
  onTap: () async {
    final entries = values.toList(growable: false);
    final value = await showAppSheet<T>(context, (sheetContext) {
      final scheme = Theme.of(sheetContext).colorScheme;
      return SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * .76,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppSheetHeading(title: title),
              Divider(height: 1, color: scheme.outlineVariant),
              Flexible(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 7, 12, 12),
                  shrinkWrap: true,
                  itemCount: entries.length,
                  separatorBuilder: (_, _) => Divider(
                    height: 1,
                    indent: 12,
                    endIndent: 12,
                    color: scheme.outlineVariant,
                  ),
                  itemBuilder: (context, index) {
                    final item = entries[index];
                    final selected = item == current;
                    return ListTile(
                      minTileHeight: 51,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      leading: optionIcon == null
                          ? null
                          : Icon(optionIcon(item)),
                      title: Text(
                        label(item),
                        style: optionTextStyle?.call(item),
                      ),
                      selected: selected,
                      selectedTileColor: scheme.secondaryContainer,
                      selectedColor: scheme.onSecondaryContainer,
                      trailing: selected
                          ? Icon(
                              platformIcon(
                                context,
                                Icons.check_rounded,
                                CupertinoIcons.check_mark,
                              ),
                              size: 21,
                            )
                          : null,
                      onTap: () => Navigator.pop(sheetContext, item),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    });
    if (context.mounted && value != null) onSelected(value);
  },
);
