# StreamX

Netflix-style Xtream IPTV player for Android (Flutter). Arabic + English, RTL aware.
The app is only a player: it ships with no channels or content.

## Build the APK (no installs on your PC)
1. Create a free GitHub account and a new repository.
2. Upload all files of this folder (keep the `.github` folder).
3. Open the **Actions** tab → **Build StreamX APK** → wait ~10 minutes.
4. Open the finished run → **Artifacts** → download `StreamX-apk`.
5. Install `app-arm64-v8a-release.apk` on your phone (allow "install unknown apps").

## Logic tests
`flutter test` runs `test/xtream_test.dart` (API client, parsing, search normalisation).

## Windows version
Run the **Build StreamX for Windows** workflow (Actions tab). Download `StreamX-windows`,
unzip it anywhere and run `streamx.exe`. Windows SmartScreen may warn once because the app is
unsigned: **More info -> Run anyway**.
