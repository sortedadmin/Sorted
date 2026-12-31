"""Adjusts the Android folder that `flutter create` generates."""
import pathlib, shutil

manifest = pathlib.Path('android/app/src/main/AndroidManifest.xml')
s = manifest.read_text()
s = s.replace('android:label="app"', 'android:label="SORTED"')
s = s.replace('<application', '<uses-permission android:name="android.permission.INTERNET"/>\n    <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>\n    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>\n    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>\n    <application', 1)
alerts = '''<meta-data android:name="com.google.firebase.messaging.default_notification_channel_id" android:value="orders"/>
        <meta-data android:name="com.google.firebase.messaging.default_notification_icon" android:resource="@drawable/ic_notify"/>
    </application>'''
s = s.replace('</application>', alerts, 1)
# Password reset and email confirmation links open the app.
link = '''<meta-data android:name="flutter_deeplinking_enabled" android:value="false"/>
            <intent-filter>
                <action android:name="android.intent.action.VIEW"/>
                <category android:name="android.intent.category.DEFAULT"/>
                <category android:name="android.intent.category.BROWSABLE"/>
                <data android:scheme="com.sortedindia.app" android:host="login-callback"/>
            </intent-filter>
        </activity>'''
s = s.replace('</activity>', link, 1)
assert 'SORTED' in s and 'login-callback' in s
manifest.write_text(s)

shutil.copy('tool/MainActivity.kt', 'android/app/src/main/kotlin/com/sortedindia/app/MainActivity.kt')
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
