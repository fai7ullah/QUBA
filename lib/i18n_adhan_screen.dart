// Strings for the full-screen Adhan screen (native AdhanActivity: Stop /
// Snooze) and the optional live next-prayer countdown notification
// (2026-12-08). Same shape as QubaStrings._strings and merged into it
// (see QubaStrings.all), so test/i18n_test.dart checks every key in all
// five languages with matching placeholders.
//
// Pashto, Dari, Urdu and Arabic are careful first drafts — have a native
// speaker review them. Kept in its own file so these features do not
// collide with other edits to i18n.dart.
const Map<String, Map<String, String>> adhanScreenStrings = {
  // ---- Full-screen Adhan screen ----
  "adhan_snooze": {
    'en': "Snooze 5 min",
    'ps': "۵ دقیقې وروسته",
    'fa': "۵ دقیقه بعد",
    'ur': "5 منٹ بعد",
    'ar': "غفوة ٥ دقائق",
  },
  "adhan_snoozed": {
    'en': "The Adhan will play again in 5 minutes",
    'ps': "اذان به ۵ دقیقې وروسته بیا غږېږي",
    'fa': "اذان ۵ دقیقه بعد دوباره پخش می‌شود",
    'ur': "اذان 5 منٹ بعد دوبارہ چلے گی",
    'ar': "سيُرفع الأذان مجددًا بعد ٥ دقائق",
  },
  "adhan_screen_heading": {
    'en': "It is time for prayer",
    'ps': "د لمانځه وخت دی",
    'fa': "وقت نماز است",
    'ur': "نماز کا وقت ہو گیا ہے",
    'ar': "حان وقت الصلاة",
  },
  "adhan_screen_test": {
    'en': "Test Adhan",
    'ps': "د اذان آزموینه",
    'fa': "آزمایش اذان",
    'ur': "اذان کی جانچ",
    'ar': "تجربة الأذان",
  },
  "adhan_screen_note": {
    'en': "At prayer time a full-screen Adhan screen appears, even on the lock screen, with Stop and Snooze 5 min buttons.",
    'ps': "د لمانځه پر وخت د اذان بشپړه پرده ښکاري، حتی په قلف شوې پردې هم، د ودرولو او ۵ دقیقو ځنډ تڼیو سره.",
    'fa': "هنگام نماز صفحهٔ کامل اذان، حتی روی صفحهٔ قفل، با دکمه‌های توقف و ۵ دقیقه بعد نمایش داده می‌شود.",
    'ur': "نماز کے وقت لاک اسکرین پر بھی پوری اسکرین پر اذان کا صفحہ آتا ہے، جس میں روکیں اور 5 منٹ بعد کے بٹن ہوتے ہیں۔",
    'ar': "عند وقت الصلاة تظهر شاشة الأذان بملء الشاشة، حتى على شاشة القفل، مع زرّي الإيقاف والغفوة ٥ دقائق.",
  },

  // ---- Live next-prayer countdown notification ----
  "countdown_notif": {
    'en': "Countdown in notification bar",
    'ps': "په خبرتیا پټه کې شمېرنه",
    'fa': "شمارش معکوس در نوار اعلان",
    'ur': "نوٹیفکیشن بار میں الٹی گنتی",
    'ar': "العدّ التنازلي في شريط الإشعارات",
  },
  "countdown_notif_desc": {
    'en': "A quiet, always-on notification showing the next prayer and a live countdown to it.",
    'ps': "یوه چوپه، تل ښکاره خبرتیا چې راتلونکی لمونځ او تر هغه ژوندۍ شمېرنه ښيي.",
    'fa': "یک اعلان بی‌صدا و همیشگی که نماز بعدی و شمارش معکوس زنده تا آن را نشان می‌دهد.",
    'ur': "ایک خاموش، ہمیشہ نظر آنے والی اطلاع جو اگلی نماز اور اس تک کی براہِ راست الٹی گنتی دکھاتی ہے۔",
    'ar': "إشعار هادئ دائم يعرض الصلاة القادمة وعدًّا تنازليًا مباشرًا لها.",
  },
  "countdown_notif_title": {
    'en': "Next: {prayer} {time}",
    'ps': "بل: {prayer} {time}",
    'fa': "بعدی: {prayer} {time}",
    'ur': "اگلی: {prayer} {time}",
    'ar': "التالية: {prayer} {time}",
  },
  "countdown_notif_body": {
    'en': "Time left until the Adhan",
    'ps': "تر اذانه پاتې وخت",
    'fa': "زمان باقی‌مانده تا اذان",
    'ur': "اذان تک باقی وقت",
    'ar': "الوقت المتبقي حتى الأذان",
  },
  "countdown_channel": {
    'en': "Next prayer countdown",
    'ps': "د راتلونکي لمانځه شمېرنه",
    'fa': "شمارش معکوس نماز بعدی",
    'ur': "اگلی نماز کی الٹی گنتی",
    'ar': "العدّ التنازلي للصلاة القادمة",
  },
  "countdown_channel_desc": {
    'en':
        "Silent ongoing notification with a live countdown to the next prayer",
    'ps': "چوپه دوامداره خبرتیا د راتلونکي لمانځه تر ژوندۍ شمېرنې سره",
    'fa': "اعلان دائمی بی‌صدا با شمارش معکوس زنده تا نماز بعدی",
    'ur': "اگلی نماز تک براہِ راست الٹی گنتی کے ساتھ خاموش مستقل اطلاع",
    'ar': "إشعار دائم صامت مع عدّ تنازلي مباشر للصلاة القادمة",
  },
};
