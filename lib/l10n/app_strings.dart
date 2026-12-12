import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppLang { ru, en }

const String _kAppLangPrefKey = 'app_language';

final appLanguageProvider =
    NotifierProvider<AppLanguageNotifier, AppLang>(AppLanguageNotifier.new);

class AppLanguageNotifier extends Notifier<AppLang> {
  @override
  AppLang build() {
    Future.microtask(_loadSaved);
    final sys = PlatformDispatcher.instance.locale.languageCode.toLowerCase();
    return sys == 'ru' ? AppLang.ru : AppLang.en;
  }

  Future<void> _loadSaved() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_kAppLangPrefKey);
    if (saved == 'ru') {
      state = AppLang.ru;
    } else if (saved == 'en') {
      state = AppLang.en;
    }
  }

  Future<void> setLang(AppLang lang) async {
    state = lang;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kAppLangPrefKey, lang == AppLang.ru ? 'ru' : 'en');
  }
}

class S {
  final AppLang lang;
  const S(this.lang);

  bool get isRu => lang == AppLang.ru;
  String get speechLocale => isRu ? 'ru_RU' : 'en_US';

  // App & Tabs
  String get appTitle => isRu ? 'Дневник ИИ' : 'AI Diary';
  String get tabDiary => isRu ? 'Дневник' : 'Diary';
  String get tabFeed => isRu ? 'Лента' : 'Feed';
  String get tabCalendar => isRu ? 'Календарь' : 'Calendar';
  String get tabArchive => isRu ? 'Архивариус' : 'Archivist';
  String get tabSettings => isRu ? 'Настройки' : 'Settings';

  // Weekdays & Months
  List<String> get weekdays => isRu
      ? const ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс']
      : const ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'];

  List<String> get weekdaysFull => isRu
      ? const [
          'Понедельник', 'Вторник', 'Среда', 'Четверг',
          'Пятница', 'Суббота', 'Воскресенье',
        ]
      : const [
          'Monday', 'Tuesday', 'Wednesday', 'Thursday',
          'Friday', 'Saturday', 'Sunday',
        ];

  String formatTodaySubtitle(DateTime dt) {
    final wd = weekdaysFull[dt.weekday - 1];
    final m = monthsGenitive[dt.month - 1];
    return isRu ? '$wd, ${dt.day} $m' : '$wd, $m ${dt.day}';
  }

  String get quickDictate => isRu ? 'Надиктовать' : 'Dictate';
  String get quickPhoto => isRu ? 'Фото' : 'Photo';
  String get quickCamera => isRu ? 'Камера' : 'Camera';
  String get quickText => isRu ? 'Текст' : 'Text';
  String get emptyGlassTitle =>
      isRu ? 'Начните свой локальный дневник' : 'Start your local diary';
  String get emptyGlassSubtitle => isRu
      ? 'Надиктуйте мысль, добавьте фото или напишите пару строк — всё хранится только на вашем телефоне.'
      : 'Dictate a thought, add a photo, or write a few lines — everything stays strictly on your device.';
  String get searchHint => isRu
      ? 'Поиск по записям, тегам, датам...'
      : 'Search entries, tags, dates...';
  String get searchEmpty =>
      isRu ? 'По этому запросу ничего не найдено.' : 'No matching entries found.';

  List<String> get monthsFull => isRu
      ? const [
          'Январь', 'Февраль', 'Март', 'Апрель', 'Май', 'Июнь',
          'Июль', 'Август', 'Сентябрь', 'Октябрь', 'Ноябрь', 'Декабрь',
        ]
      : const [
          'January', 'February', 'March', 'April', 'May', 'June',
          'July', 'August', 'September', 'October', 'November', 'December',
        ];

  List<String> get monthsShort => isRu
      ? const [
          'Янв', 'Фев', 'Мар', 'Апр', 'Май', 'Июн',
          'Июл', 'Авг', 'Сен', 'Окт', 'Ноя', 'Дек',
        ]
      : const [
          'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
          'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
        ];

  List<String> get monthsGenitive => isRu
      ? const [
          'января', 'февраля', 'марта', 'апреля', 'мая', 'июня',
          'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря',
        ]
      : const [
          'January', 'February', 'March', 'April', 'May', 'June',
          'July', 'August', 'September', 'October', 'November', 'December',
        ];

  String formatHumanDate(String isoDate) {
    final parts = isoDate.split('-');
    if (parts.length != 3) return isoDate;
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);
    if (year == null || month == null || day == null || month < 1 || month > 12) {
      return isoDate;
    }
    final nowYear = DateTime.now().year;
    final base = isRu
        ? '$day ${monthsGenitive[month - 1]}'
        : '${monthsGenitive[month - 1]} $day';
    return year == nowYear ? base : '$base $year';
  }

  // Feed & Cards
  String get voiceHint => isRu ? 'Надиктовать день...' : 'Dictate your day...';
  String get emptyFeed => isRu
      ? 'Пока нет ни одной записи.\nНажмите на микрофон или «+», чтобы сохранить мысли за сегодня.'
      : 'No entries yet.\nTap the mic or «+» to capture your thoughts today.';
  String emptyForDate(String date) => isRu
      ? 'За ${formatHumanDate(date)} записей пока нет.'
      : 'No entries for ${formatHumanDate(date)} yet.';
  String get showAllFeed => isRu ? 'Показать всю ленту' : 'Show all entries';
  String get aiAnalyzing => isRu ? 'ИИ разбирает...' : 'AI analyzing...';
  String get deleteEntry => isRu ? 'Удалить запись' : 'Delete entry';
  String get deleteTitle => isRu ? 'Удалить запись?' : 'Delete entry?';
  String deleteConfirm(String date) => isRu
      ? 'Запись за ${formatHumanDate(date)} будет удалена без возможности восстановления.'
      : 'The entry for ${formatHumanDate(date)} will be permanently deleted.';
  String get cancel => isRu ? 'Отмена' : 'Cancel';
  String get delete => isRu ? 'Удалить' : 'Delete';
  String get hidden => isRu ? 'Скрыто' : 'Hidden';
  String get today => isRu ? 'Сегодня' : 'Today';
  String get allFeed => isRu ? 'Вся лента' : 'All entries';

  // Create Entry & Follow-up
  String entryFor(String date) => isRu
      ? 'Запись за ${formatHumanDate(date)}'
      : 'Entry for ${formatHumanDate(date)}';
  String get listening => isRu ? 'Слушаю...' : 'Listening...';
  String get entryHint => isRu
      ? 'Напишите или надиктуйте, как прошёл день...'
      : 'Write or dictate how your day went...';
  String get privacyHint => isRu
      ? 'Личный текст или фото можно ||скрыть|| от чужих глаз.'
      : 'Private text or photos can be ||hidden|| from prying eyes.';
  String get hideAction => isRu ? 'Скрыть' : 'Hide';
  String get hidePhoto => isRu ? 'Скрыть фото' : 'Hide photo';
  String get showPhoto => isRu ? 'Показать фото' : 'Show photo';
  String get save => isRu ? 'Сохранить' : 'Save';
  String get photoNoCaption =>
      isRu ? 'Фотография без подписи' : 'Photo without caption';
  String get answerHint => isRu ? 'Ваш ответ...' : 'Your reply...';
  String get hideTextBtn => isRu ? 'Скрыть текст' : 'Hide text';
  String get appendBtn => isRu ? 'Дополнить' : 'Add reply';

  // Archive
  String get archiveHint => isRu
      ? 'Например: Что радовало меня этой осенью? Какие идеи я записывал в прошлом месяце?'
      : 'E.g.: What made me happy last week? What ideas did I write down this month?';
  String get archiveEmptyHint => isRu
      ? 'Спросите о прошлых событиях, эмоциях или идеях.\nИИ отвечает строго по вашим записям и прикрепляет ссылки на конкретные дни.'
      : 'Ask about past events, feelings, or ideas.\nAI answers strictly from your diary and links to the exact days.';
  String get archiveReading =>
      isRu ? 'Архивариус листает дневник' : 'Archivist is reading your diary';
  String get archiveWriting =>
      isRu ? 'Формулирую ответ' : 'Writing the answer';
  String get archiveSources =>
      isRu ? 'Источники в дневнике:' : 'Diary sources:';
  String get expandField =>
      isRu ? 'Растянуть на весь экран' : 'Expand field';
  String get collapseField => isRu ? 'Свернуть поле' : 'Collapse field';

  // Settings
  String get appearance => isRu ? 'Оформление' : 'Appearance';
  String get themeAuto => isRu ? 'Авто' : 'Auto';
  String get themeLight => isRu ? 'Светлая' : 'Light';
  String get themeDark => isRu ? 'Тёмная' : 'Dark';
  String get language => isRu ? 'Язык' : 'Language';
  String get localAi => isRu ? 'Локальная нейросеть' : 'Local AI Model';
  String get modelNotInstalled =>
      isRu ? 'Модель не установлена' : 'No model installed';
  String get changeModel =>
      isRu ? 'Сменить или обновить модель' : 'Change or update model';
  String get downloadModel =>
      isRu ? 'Скачать локальную модель' : 'Download local model';
  String get backupTitle =>
      isRu ? 'Резервное копирование (ZIP)' : 'Backup & Restore (ZIP)';
  String get backupDesc => isRu
      ? 'Сохраните базу дневника и все фото в один локальный архив для переноса на новое устройство.'
      : 'Save your diary database and all photos into a single local archive to transfer to another device.';
  String get createBackup => isRu ? 'Создать' : 'Export';
  String get restoreBackup => isRu ? 'Восстановить' : 'Restore';
  String get backupRestored => isRu
      ? 'Дневник успешно восстановлен из бэкапа!'
      : 'Diary restored from backup!';
  String get updateTitle =>
      isRu ? 'Обновление приложения' : 'App Updates';
  String currentVersionLabel(String v) =>
      isRu ? 'Текущая версия: v$v' : 'Current version: v$v';
  String get checkUpdatesBtn =>
      isRu ? 'Проверить обновления' : 'Check for updates';
  String get checkingUpdates =>
      isRu ? 'Проверяю обновления...' : 'Checking for updates...';
  String upToDateLabel(String v) =>
      isRu ? 'У вас последняя версия (v$v)' : 'You are up to date (v$v)';
  String updateAvailableLabel(String v) =>
      isRu ? 'Доступна новая версия v$v!' : 'New version v$v available!';
  String downloadUpdateBtn(String v) =>
      isRu ? 'Скачать v$v (.apk)' : 'Download v$v (.apk)';
  String get updateError => isRu
      ? 'Не удалось проверить обновления. Проверьте интернет.'
      : 'Could not check for updates. Please check your connection.';
  String updateBannerTitle(String v) =>
      isRu ? 'Доступно обновление v$v' : 'Update v$v available';
  String get updateBannerSubtitle =>
      isRu ? 'Найдено при еженедельной проверке по Wi‑Fi' : 'Found during weekly Wi‑Fi check';
  String get updateBannerAction => isRu ? 'Скачать' : 'Download';

  // Onboarding
  String get skip => isRu ? 'Пропустить' : 'Skip';
  String get onboardingTitle => isRu
      ? 'Ваш дневник никогда\nне покидает телефон'
      : 'Your diary never\nleaves your phone';
  String get onboardingSubtitle => isRu
      ? 'Нейросеть работает локально на вашем устройстве — без облака, подписок и интернета.'
      : 'The AI runs locally on your device — no cloud, no subscriptions, no internet required.';
  String get scanningDevice => isRu
      ? 'Анализируем характеристики телефона...'
      : 'Checking device specs...';
  String get chooseModel => isRu ? 'Выберите модель ИИ' : 'Choose an AI model';
  String get ramLabel => isRu ? 'ОЗУ' : 'RAM';
  String get freeLabel => isRu ? 'Свободно' : 'Free';
  String get cpuLabel => isRu ? 'Процессор' : 'CPU';
  String get downloadedBadge => isRu ? 'Скачана' : 'Installed';
  String get recommendedBadge => isRu ? 'Рекомендуем' : 'Recommended';
  String get selectInstalledBtn =>
      isRu ? 'Выбрать модель (уже скачана)' : 'Use model (already installed)';
  String get resumeDownloadBtn => isRu ? 'Докачать модель' : 'Resume download';
  String downloadAndStart(String size) =>
      isRu ? 'Скачать ($size) и начать' : 'Download ($size) & start';
  String get modelUnavailable =>
      isRu ? 'Модель недоступна' : 'Model unavailable';
  String get retry => isRu ? 'Повторить' : 'Retry';
  String get doNotCloseWarning => isRu
      ? 'Не закрывайте и не сворачивайте Дневник до завершения загрузки.'
      : 'Do not close or minimize the app until the download finishes.';
  String get preparingDownload =>
      isRu ? 'Подготовка загрузки...' : 'Preparing download...';
}

extension AppStringsRef on WidgetRef {
  S get s => S(watch(appLanguageProvider));
}
