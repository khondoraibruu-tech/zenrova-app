# Zenrova: browser-only GitHub build guide

You do not need to install Flutter, Android Studio, or Git locally. GitHub Actions runs the Android build in the cloud. You only need a browser and an internet connection.

## 1. Create the GitHub repository

1. Sign in at https://github.com.
2. Create a new **private**, empty repository named `zenrova-app`.
3. Do not initialize it with a README, license, or .gitignore.

## 2. Upload the source files

1. Download and extract the Zenrova source ZIP.
2. Open the `zenrova_app` folder.
3. Upload its contents to the root of your GitHub repository. Include `.github/workflows/android-build.yml` (the `.github` folder is important).
4. Confirm that `pubspec.yaml`, `lib/`, `docs/`, and `.github/` appear at the repository root. Do not upload only the ZIP file.
5. Commit the uploaded files to the `main` branch.

If the GitHub web uploader does not preserve the `.github` folder, create `.github/workflows/android-build.yml` in GitHub using **Add file → Create new file**, then paste the workflow contents from the source ZIP.

## 3. Run the cloud build

1. Open the repository's **Actions** tab.
2. Select **Build Zenrova Android**.
3. If needed, click **Run workflow**, choose `main`, and confirm.
4. Wait for the workflow to finish. A green check means the workflow completed successfully; inspect the build log if it fails.
5. Open the completed run and download the `zenrova-android-release` artifact.
6. Extract the downloaded artifact ZIP. It contains `app-release.apk` and `app-release.aab`.

## 4. Install the test APK

Transfer `app-release.apk` to your Android phone and open it. If Android asks, allow installation from that browser or file manager. Install only builds from your own repository.

## 5. Important before Google Play publishing

The first cloud build is a development/testing build and uses the generated default signing configuration. A production Google Play release requires a private upload key and Play App Signing. Configure the key securely using GitHub Actions secrets; never upload the keystore or passwords to the repository.

The app is currently a local/offline, single-device MVP. Test calculations, stock deduction, app upgrades, backup/recovery, and data integrity. Add a privacy policy, app icon, store screenshots, support contact, secure backup, cloud sync, accounts, subscription billing, and ad integration before a commercial launch.
