# النشر
## 1. ملفات التحديث (استضافة ثابتة على HTTPS)
    python3 tool/prices_to_json.py prices.csv --base-url https://HOST/data --source "اسم المصدر"
    python3 tool/publish_catalog.py --base-url https://HOST/data --source "اسم المصدر"
ارفع محتويات `dist/`، ثم ابنِ التطبيق:

    flutter build appbundle --release \
      --dart-define=PRICES_MANIFEST_URL=https://HOST/data/prices-manifest.json \
      --dart-define=CATALOG_MANIFEST_URL=https://HOST/data/catalog-manifest.json \
      --dart-define=ADMOB_BANNER_ID=ca-app-pub-XXXX/YYYY \
      --dart-define=ADMOB_INTERSTITIAL_ID=ca-app-pub-XXXX/ZZZZ

قالب الأسعار `tool/prices_template.csv` (يقبل CSV، وXLSX بعد `pip install openpyxl`).
معرّف تطبيق AdMob: متغير البيئة `ADMOB_APP_ID` قبل `tool/setup_android.sh`. الافتراضي إعلانات اختبار.

## 2. التوقيع
اتبع https://docs.flutter.dev/deployment/android لإنشاء keystore وإعداد `android/app/build.gradle.kts`.
لا ترفع المفتاح إلى المستودع. بعد توليد `android/` أضفه للمستودع حتى لا يضيع إعداد التوقيع.

## 3. قبل Google Play
- مصدر أدوية موثق أو إذن مكتوب (docs/data_sources).
- سياسة خصوصية على رابط عام، وملء Data safety (إعلانات AdMob).
- إقرار تطبيقات الصحة وإقرار إذن SCHEDULE_EXACT_ALARM.
- رسالة موافقة UMP إن نُشر في أوروبا.
- اختبار التذكيرات على أجهزة حقيقية: إعادة التشغيل، توفير البطارية، تغيير التوقيت.
