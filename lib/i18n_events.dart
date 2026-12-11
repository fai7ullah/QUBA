// Strings for the Islamic events countdown (2026-12-11): the Home card
// and the Upcoming events screen. Same shape as QubaStrings._strings and
// merged into it (see QubaStrings.all), so test/i18n_test.dart checks
// every key in all five languages. Pashto, Dari, Urdu and Arabic are
// careful first drafts — have a native speaker review them.
//
// Event names themselves reuse the existing notable_* keys.
const Map<String, Map<String, String>> eventsStrings = {
  "events_title": {
    'en': "Islamic events",
    'ps': "اسلامي مناسبتونه",
    'fa': "مناسبت‌های اسلامی",
    'ur': "اسلامی مواقع",
    'ar': "المناسبات الإسلامية",
  },
  "events_subtitle": {
    'en': "Upcoming in the next 12 months",
    'ps': "په راتلونکو ۱۲ میاشتو کې",
    'fa': "در ۱۲ ماه آینده",
    'ur': "اگلے 12 مہینوں میں",
    'ar': "خلال الأشهر الاثني عشر القادمة",
  },
  "events_desc": {
    'en': "Countdown to Ramadan, Eid and other notable days",
    'ps': "تر روژې، اختر او نورو مهمو ورځو پورې شمېرنه",
    'fa': "شمارش معکوس تا رمضان، عید و روزهای مهم دیگر",
    'ur': "رمضان، عید اور دیگر اہم دنوں تک الٹی گنتی",
    'ar': "العدّ التنازلي لرمضان والعيد والأيام المهمة الأخرى",
  },
  "events_next": {
    'en': "Next event",
    'ps': "راتلونکې مناسبت",
    'fa': "مناسبت بعدی",
    'ur': "اگلا موقع",
    'ar': "المناسبة القادمة",
  },
  "events_view_all": {
    'en': "View all",
    'ps': "ټول وګورئ",
    'fa': "دیدن همه",
    'ur': "سب دیکھیں",
    'ar': "عرض الكل",
  },
  "events_today": {
    'en': "Today",
    'ps': "نن",
    'fa': "امروز",
    'ur': "آج",
    'ar': "اليوم",
  },
  "events_tomorrow": {
    'en': "Tomorrow",
    'ps': "سبا",
    'fa': "فردا",
    'ur': "کل",
    'ar': "غدًا",
  },
  "events_in_days": {
    'en': "in {n} days",
    'ps': "په {n} ورځو کې",
    'fa': "{n} روز دیگر",
    'ur': "{n} دن میں",
    'ar': "بعد {n} يومًا",
  },
  "events_days_left": {
    'en': "{n} days",
    'ps': "{n} ورځې",
    'fa': "{n} روز",
    'ur': "{n} دن",
    'ar': "{n} يومًا",
  },
  "events_note": {
    'en': "Dates follow the civil Hijri calendar and may differ by a day depending on moon sighting in your country. You can adjust the Hijri date in Settings.",
    'ps': "نېټې د مدني هجري کلیزې له مخې دي او ښايي ستاسو په هېواد کې د سپوږمۍ لیدلو له امله یوه ورځ توپیر ولري. هجري نېټه په تنظیماتو کې سمولی شئ.",
    'fa': "تاریخ‌ها بر اساس تقویم هجری مدنی است و ممکن است بسته به رؤیت هلال در کشور شما یک روز تفاوت داشته باشد. می‌توانید تاریخ هجری را در تنظیمات اصلاح کنید.",
    'ur': "تاریخیں سول ہجری کیلنڈر کے مطابق ہیں اور آپ کے ملک میں چاند دیکھنے کے لحاظ سے ایک دن کا فرق ہو سکتا ہے۔ آپ ترتیبات میں ہجری تاریخ درست کر سکتے ہیں۔",
    'ar': "التواريخ وفق التقويم الهجري المدني وقد تختلف بيوم حسب رؤية الهلال في بلدك. يمكنك تعديل التاريخ الهجري من الإعدادات.",
  },
};
