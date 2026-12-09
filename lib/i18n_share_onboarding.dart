// Strings for the verse-card share preview (2026-12-08) and the
// three-step first-run onboarding. Same shape as
// QubaStrings._strings and merged into it (see QubaStrings.all), so
// test/i18n_test.dart checks every key in all five languages with
// matching placeholders. Pashto / Dari / Urdu / Arabic are careful
// first drafts — have a native speaker review them.
//
// Kept in its own file so these features do not collide with other
// edits to i18n.dart.
const Map<String, Map<String, String>> shareOnboardingStrings = {
  // ---- Verse card share preview ----
  "share_card_title": {
    'en': "Share verse",
    'ps': "آیت شریک کړئ",
    'fa': "اشتراک آیه",
    'ur': "آیت شیئر کریں",
    'ar': "مشاركة الآية",
  },
  "share_card_share": {
    'en': "Share image",
    'ps': "انځور شریک کړئ",
    'fa': "اشتراک تصویر",
    'ur': "تصویر شیئر کریں",
    'ar': "مشاركة الصورة",
  },
  "share_style_light": {
    'en': "Light",
    'ps': "روښانه",
    'fa': "روشن",
    'ur': "ہلکا",
    'ar': "فاتح",
  },
  "share_style_emerald": {
    'en': "Emerald",
    'ps': "زمردي",
    'fa': "زمردی",
    'ur': "زمردی",
    'ar': "زمردي",
  },
  "share_style_dark": {
    'en': "Dark",
    'ps': "تیاره",
    'fa': "تیره",
    'ur': "گہرا",
    'ar': "داكن",
  },

  // ---- Onboarding ----
  "onboard_back": {
    'en': "Back",
    'ps': "شاته",
    'fa': "برگشت",
    'ur': "واپس",
    'ar': "رجوع",
  },
  "onboard_step": {
    'en': "Step {n} of {total}",
    'ps': "{n} ګام له {total} څخه",
    'fa': "مرحلهٔ {n} از {total}",
    'ur': "{total} میں سے مرحلہ {n}",
    'ar': "الخطوة {n} من {total}",
  },
  "onboard_location_current": {
    'en': "Prayer times will use",
    'ps': "د لمانځه وختونه به دا ځای کاروي",
    'fa': "اوقات نماز بر اساس این موقعیت است",
    'ur': "نماز کے اوقات اس مقام کے مطابق ہوں گے",
    'ar': "ستُحسب أوقات الصلاة حسب",
  },
  "onboard_location_gps_sub": {
    'en': "Most accurate prayer times and Qibla",
    'ps': "د لمانځه وختونه او قبله تر ټولو دقیق",
    'fa': "دقیق‌ترین اوقات نماز و قبله",
    'ur': "نماز کے اوقات اور قبلہ سب سے درست",
    'ar': "أدق أوقات الصلاة واتجاه القبلة",
  },
  "onboard_location_default_sub": {
    'en': "You can change it anytime in Settings",
    'ps': "هر وخت یې په تنظیماتو کې بدلولی شئ",
    'fa': "هر زمان در تنظیمات قابل تغییر است",
    'ur': "آپ اسے کسی بھی وقت ترتیبات میں بدل سکتے ہیں",
    'ar': "يمكنك تغييره في أي وقت من الإعدادات",
  },
  "onboard_location_denied": {
    'en': "Location permission was not granted. Kabul is used for now — you can change it later in Settings.",
    'ps': "د ځای اجازه ورنه کړل شوه. اوس کابل کارول کېږي — وروسته یې په تنظیماتو کې بدلولی شئ.",
    'fa': "اجازهٔ موقعیت داده نشد. فعلاً کابل استفاده می‌شود — بعداً در تنظیمات تغییرش دهید.",
    'ur': "مقام کی اجازت نہیں ملی۔ ابھی کابل استعمال ہو رہا ہے — بعد میں ترتیبات میں بدل سکتے ہیں۔",
    'ar': "لم يُمنح إذن الموقع. تُستخدم كابول الآن — يمكنك تغييرها لاحقاً من الإعدادات.",
  },
  "onboard_location_failed": {
    'en': "Couldn't find your location. Kabul is used for now.",
    'ps': "ستاسو ځای ونه موندل شو. اوس کابل کارول کېږي.",
    'fa': "موقعیت شما پیدا نشد. فعلاً کابل استفاده می‌شود.",
    'ur': "آپ کا مقام نہیں مل سکا۔ ابھی کابل استعمال ہو رہا ہے۔",
    'ar': "تعذّر تحديد موقعك. تُستخدم كابول الآن.",
  },
  "onboard_adhan_title": {
    'en': "Choose your Adhan",
    'ps': "خپل اذان وټاکئ",
    'fa': "اذان خود را انتخاب کنید",
    'ur': "اپنی اذان منتخب کریں",
    'ar': "اختر الأذان",
  },
  "onboard_adhan_body": {
    'en': "Pick the voice you'd like to hear at each prayer time. Tap play to listen first.",
    'ps': "هغه غږ وټاکئ چې غواړئ د هر لمانځه په وخت یې واورئ. د اورېدو لپاره پلې کېکاږئ.",
    'fa': "صدایی را که می‌خواهید در هر وقت نماز بشنوید انتخاب کنید. برای شنیدن، پخش را بزنید.",
    'ur': "وہ آواز منتخب کریں جو آپ ہر نماز کے وقت سننا چاہتے ہیں۔ سننے کے لیے پلے دبائیں۔",
    'ar': "اختر الصوت الذي تودّ سماعه عند كل صلاة. اضغط تشغيل للاستماع أولاً.",
  },
  "onboard_preview": {
    'en': "Preview",
    'ps': "واورئ",
    'fa': "پیش‌نمایش",
    'ur': "سنیں",
    'ar': "استماع",
  },
  "onboard_stop": {
    'en': "Stop",
    'ps': "ودرول",
    'fa': "توقف",
    'ur': "روکیں",
    'ar': "إيقاف",
  },
  "onboard_notif_title": {
    'en': "Allow notifications",
    'ps': "خبرتیاوو ته اجازه ورکړئ",
    'fa': "اجازهٔ اعلان‌ها",
    'ur': "اطلاعات کی اجازت دیں",
    'ar': "السماح بالإشعارات",
  },
  "onboard_notif_body": {
    'en': "QUBA needs this permission to call the Adhan on time.",
    'ps': "قوبا دې اجازې ته اړتیا لري چې اذان پر وخت وکړي.",
    'fa': "قبا برای پخش به‌موقع اذان به این اجازه نیاز دارد.",
    'ur': "اذان بروقت سنانے کے لیے قوبا کو اس اجازت کی ضرورت ہے۔",
    'ar': "يحتاج قُبا هذا الإذن ليرفع الأذان في وقته.",
  },
  "onboard_notif_allow": {
    'en': "Allow",
    'ps': "اجازه",
    'fa': "اجازه",
    'ur': "اجازت دیں",
    'ar': "سماح",
  },
  "onboard_notif_granted": {
    'en': "Notifications are on",
    'ps': "خبرتیاوې فعالې دي",
    'fa': "اعلان‌ها روشن است",
    'ur': "اطلاعات آن ہیں",
    'ar': "الإشعارات مفعّلة",
  },
  "onboard_notif_denied": {
    'en': "Notifications are off — you can turn them on later in Settings.",
    'ps': "خبرتیاوې بندې دي — وروسته یې په تنظیماتو کې فعالولی شئ.",
    'fa': "اعلان‌ها خاموش است — بعداً می‌توانید در تنظیمات روشنش کنید.",
    'ur': "اطلاعات بند ہیں — آپ بعد میں ترتیبات میں آن کر سکتے ہیں۔",
    'ar': "الإشعارات متوقفة — يمكنك تفعيلها لاحقاً من الإعدادات.",
  },
};
