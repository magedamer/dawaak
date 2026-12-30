# دواك – DAWAAK (1.0.0)

دليل أدوية مصرية يعمل دون إنترنت.

## الوظائف
دليل وبحث (عربي/إنجليزي/مادة فعالة/شركة/باركود)، تفاصيل، مفضلة، أدويتي، تذكيرات (يومي/أسبوعي/كل عدة أيام،
تأجيل وتسجيل)، روشتات بالصور، نسخ احتياطي مشفر، تحديث أسعار ودليل مع SHA-256 ورجوع، ماسح باركود، AdMob (اختباري).

## غير منفذ
الواجهة الإنجليزية، التحديثات الجزئية للدليل (يُنزّل كاملًا مضغوطًا)، إعداد توقيع النشر.

## البناء
**GitHub Actions:** ارفع المشروع إلى مستودع، ثم حمّل `dawaak-apk` من تبويب Actions.

**محليًا** (Flutter stable، ‏Dart 3.12 أو أحدث):

    ./tool/setup_android.sh      # يولّد مجلد android بما يوافق إصدارك (استخدم Git Bash على ويندوز)
    flutter pub get
    flutter analyze && flutter test
    flutter build apk --release

الـAPK الناتج موقّع بمفتاح التطوير: للتجربة فقط، لا للنشر.

## إعادة بناء قاعدة الأدوية

    python3 -I tool/build_catalog.py egyptian-drugs.csv --revision <sha> --data-date 2026-06

انظر [مصادر البيانات](docs/data_sources/README.md).

النشر والتحديثات: [docs/release](docs/release/README.md).
