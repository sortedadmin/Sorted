"""Adjusts the Android folder that `flutter create` generates."""
import pathlib, shutil

manifest = pathlib.Path('android/app/src/main/AndroidManifest.xml')
s = manifest.read_text()
s = s.replace('android:label="app"', 'android:label="Sorted Admin"')
s = s.replace('<application', '<uses-permission android:name="android.permission.INTERNET"/>\n    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>\n    <application', 1)
alerts = '''<meta-data android:name="com.google.firebase.messaging.default_notification_channel_id" android:value="orders"/>
        <meta-data android:name="com.google.firebase.messaging.default_notification_icon" android:resource="@drawable/ic_notify"/>
    </application>'''
s = s.replace('</application>', alerts, 1)
assert 'Sorted Admin' in s
manifest.write_text(s)

shutil.copy('tool/MainActivity.kt', 'android/app/src/main/kotlin/com/sortedindia/admin/MainActivity.kt')
shutil.copytree('tool/res', 'android/app/src/main/res', dirs_exist_ok=True)

gradle = pathlib.Path('android/app/build.gradle.kts')
gradle.write_text(gradle.read_text() + '''
if (System.getenv("KEYSTORE_FILE") != null) {
    android {
        signingConfigs {
            create("upload") {
                storeFile = file(System.getenv("KEYSTORE_FILE"))
                storeType = "pkcs12"
                storePassword = System.getenv("SIGNING_PASSWORD")
                keyAlias = "sorted"
                keyPassword = System.getenv("SIGNING_PASSWORD")
            }
        }
        buildTypes {
            getByName("release") { signingConfig = signingConfigs.getByName("upload") }
        }
    }
}
''')
