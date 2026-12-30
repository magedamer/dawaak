"""Applies DAWAAK's Android settings to the freshly generated project. Safe to re-run."""
import os, re, shutil
from pathlib import Path

def edit(path, marker, change):
    text = path.read_text(encoding='utf-8')
    if marker in text: return
    new = change(text)
    if new == text: raise SystemExit(f'could not patch {path}: template changed')
    path.write_text(new, encoding='utf-8')

manifest = Path('android/app/src/main/AndroidManifest.xml')
app_id = os.environ.get('ADMOB_APP_ID') or 'ca-app-pub-3940256099942544~3347511713'  # Google test id
permissions = ''.join(f'    <uses-permission android:name="android.permission.{p}"/>\n' for p in
    ['INTERNET', 'POST_NOTIFICATIONS', 'RECEIVE_BOOT_COMPLETED', 'SCHEDULE_EXACT_ALARM'])
receivers = f'''        <meta-data android:name="com.google.android.gms.ads.APPLICATION_ID" android:value="{app_id}"/>
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver"/>
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
                <action android:name="android.intent.action.QUICKBOOT_POWERON"/>
            </intent-filter>
        </receiver>
'''
edit(manifest, 'ScheduledNotificationBootReceiver', lambda t: re.sub(r'android:label="[^"]*"', 'android:label="دواك" android:allowBackup="false"', t)
     .replace('    <application', permissions + '    <application', 1).replace('    </application>', receivers + '    </application>', 1))

gradle = Path('android/app/build.gradle.kts')
edit(gradle, 'coreLibraryDesugaring', lambda t: t.replace('compileOptions {', 'compileOptions {\n        isCoreLibraryDesugaringEnabled = true', 1)
     + '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n')

res = Path('android/app/src/main/res')
for d in Path('assets/icons').glob('mipmap-*'):
    shutil.copy(d/'ic_launcher.png', res/d.name/'ic_launcher.png')
(res/'drawable').mkdir(exist_ok=True); (res/'raw').mkdir(exist_ok=True)
shutil.copy('assets/icons/ic_stat_dawaak.png', res/'drawable/ic_stat_dawaak.png')
# Keep the notification icon: resource shrinking cannot see it being used from Dart.
(res/'raw/keep.xml').write_text('<?xml version="1.0" encoding="utf-8"?>\n<resources xmlns:tools="http://schemas.android.com/tools" tools:keep="@drawable/ic_stat_dawaak"/>\n')
