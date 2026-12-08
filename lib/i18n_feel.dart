// Strings for the "feel" polish (2026-12-08): loading skeletons and the
// reusable EmptyState (bookmarks, notes, Qaza, search no-results).
// Same shape as QubaStrings._strings and merged into it (see
// QubaStrings.all), so test/i18n_test.dart checks every key in all five
// languages. Pashto, Dari, Urdu and Arabic are careful first drafts —
// have a native speaker review them.
//
// Kept in its own file so these keys do not collide with other edits to
// i18n.dart.
const Map<String, Map<String, String>> feelStrings = {
  "feel_loading": {
    'en': "Loading…",
    'ps': "لوډ کېږي…",
    'fa': "در حال بارگذاری…",
    'ur': "لوڈ ہو رہا ہے…",
    'ar': "جارٍ التحميل…",
  },
  "empty_bookmarks_title": {
    'en': "No bookmarks yet",
    'ps': "تر اوسه هېڅ نښه نشته",
    'fa': "هنوز نشانکی ندارید",
    'ur': "ابھی کوئی بُک مارک نہیں",
    'ar': "لا توجد علامات بعد",
  },
  "empty_bookmarks_hint": {
    'en': "Tap the bookmark on any verse to keep your place here.",
    'ps': "پر هر آیت د نښې تڼۍ وټپوئ، خپل ځای به دلته خوندي شي.",
    'fa': "روی نشانک هر آیه بزنید تا جای شما اینجا بماند.",
    'ur': "کسی بھی آیت پر بُک مارک دبائیں تاکہ آپ کی جگہ یہاں محفوظ رہے۔",
    'ar': "اضغط على العلامة في أي آية ليُحفظ موضعك هنا.",
  },
  "empty_notes_title": {
    'en': "No notes yet",
    'ps': "تر اوسه هېڅ یادښت نشته",
    'fa': "هنوز یادداشتی ندارید",
    'ur': "ابھی کوئی نوٹ نہیں",
    'ar': "لا توجد ملاحظات بعد",
  },
  "empty_notes_hint": {
    'en': "Add a note to any verse in the reader and it will appear here.",
    'ps': "په لوستونکي کې هر آیت ته یادښت ورزیات کړئ، دلته به ښکاره شي.",
    'fa': "در قاری به هر آیه یادداشت بیفزایید تا اینجا نمایان شود.",
    'ur': "ریڈر میں کسی بھی آیت پر نوٹ لکھیں، وہ یہاں نظر آئے گا۔",
    'ar': "أضف ملاحظة إلى أي آية في القارئ وستظهر هنا.",
  },
  "empty_open_quran": {
    'en': "Open the Quran",
    'ps': "قرآن پرانیزئ",
    'fa': "قرآن را باز کنید",
    'ur': "قرآن کھولیں",
    'ar': "افتح القرآن",
  },
  "empty_qaza_title": {
    'en': "All caught up",
    'ps': "هېڅ پاتې نه دي",
    'fa': "همه ادا شده",
    'ur': "سب ادا ہو چکا",
    'ar': "لا شيء متبقٍّ",
  },
  "empty_clear_search": {
    'en': "Clear search",
    'ps': "لټون پاک کړئ",
    'fa': "پاک کردن جستجو",
    'ur': "تلاش صاف کریں",
    'ar': "مسح البحث",
  },
};
