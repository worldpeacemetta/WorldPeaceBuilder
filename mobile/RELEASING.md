# À Table Android delivery

## Source and access

Use the personal GitHub account worldpeacemetta. Source lives in WorldPeaceBuilder. The private [distribution repository](https://github.com/worldpeacemetta/AppDistribution) owns testing, signing and private releases. Consult its current README and workflow before releasing. If the private checkout is absent, use authorized HTTPS Git access or have the owner open the private workflow. Never paste secrets into chat. Do not resurrect the public workflow in PR #63.

Cloud tasks can use the environment's Flutter installation with

```sh
export HOME=/workspace/atable-home ANDROID_HOME=/workspace/android-sdk
export PATH="/workspace/flutter-3.41.9/bin:$ANDROID_HOME/platform-tools:$PATH"
cd /workspace/WorldPeaceBuilder/mobile
flutter --version
flutter pub get --enforce-lockfile
flutter test --no-pub
flutter analyze --no-pub
```

On other machines use Flutter 3.41.9 at commit 00b0c91f06209d9e4a41f71b7a512d6eb3b9c694. Use the existing Android Gradle signing and minSdk lines as expected by the private build script. The script removes debug signing before the release build.

## Release checklist

1. Test the change and review the exact merged WorldPeaceBuilder main SHA. Check private release tags, drafts and apps/atable/release.json for the next sequential code. The private workflow passes version name and code at build time. The app reads them from Android.
2. With approval, update apps/atable/release.json (source_commit, version_name, version_code) and apps/atable/release-notes.md in AppDistribution. Keep it private, owner-only, and within the free Actions allowance with paid usage blocked. Keep all credentials in the existing private signing job. Never export keys or use the shared debug key.
3. Only worldpeacemetta dispatches **Actions → À Table Android → Run workflow** on private main. Leave publish unchecked for an unsigned rehearsal. With release approval, select publish. Check all jobs and verify private access, SHA256SUMS, certificate lineage, package com.worldpeacemetta.macrotracker and the dedicated SHA-256 fingerprint e2b9a99dc8de05b73767baf4d92c7c705410b4d325b3dc9cad613bf037165edf.
4. Only after the private asset is downloadable, update mobile/android-release.json on WorldPeaceBuilder main via review. This public file is the announcement, separate from the signed build. Use the released version (x.y.z), integer code, and short public-safe en and fr summaries. No tokens, personal details, APKs or private notes. Verify the raw main file after GitHub caching clears. Never advertise an unpublished build.
5. The app checks at startup and resume at most once per 24 hours. Profile → À Table → Check for updates bypasses the timer. The browser handles GitHub authentication. The fixed asset path is releases/download/atable-android-CODE/ATable-VERSION-codeCODE.apk in the private repository. Sign in as the owner in Chrome before opening it. Verify the APK against SHA256SUMS. Android checks signing compatibility and prompts to update. Never uninstall or clear data to resolve a mismatch.
6. Confirm version, session, journal and badges after the update. The first updater-enabled build needs one manual browser installation. Test the next higher release from within the app.

PersonalDashboard is separate. Do not change its signing or releases as part of À Table work.

## Installed release notes

Before building a new release, add its English and French in-app notes to
`mobile/release-notes/CODE.json` on WorldPeaceBuilder main. Use the same
`version`, `code`, `en` and `fr` schema as the update announcement. What’s New
loads this file using the installed build code. Keep prior files available so
older installations can still read their own notes. Publish the separate
`android-release.json` announcement only after verifying the private APK.

## Android password recovery

Before shipping build 23, verify that Supabase Auth allows the exact redirect
`com.worldpeacemetta.macrotracker://recovery` and that the recovery email uses
the Supabase confirmation URL. Request a link from the Android sign-in screen
with a test account. Open it on the same phone (PKCE) with the app running
and repeat after closing the app. Confirm that mismatched passwords are
rejected, then save a new one and verify sign-in after signing out.
