# Mobile export, device testing, IAP and ads

Monetization pillars from the brief: no energy, timers, loot boxes or pay-to-win. We sell cosmetics, a
one-time supporter pack and realm/hero expansions (non-consumables), and offer **optional rewarded ads**.
That means we need: non-consumable IAP plus restore on both stores, rewarded ads only (no forced
interstitials), and a consent flow (GDPR/UMP, ATT on iOS).

## 1. Export templates

- **Editor > Manage Export Templates > Download and Install** (they must match the exact editor version,
  for example 4.8.stable). Since 4.7 you can download templates per platform or architecture.
- `export_presets.cfg` holds the presets. Commit it, but keep secrets out of it. Godot stores credentials
  in `.godot/export_credentials.cfg` (ignored by git) and also reads them from env vars on CI.

## 2. Android

### Toolchain (4.8 docs)

- **OpenJDK 17** (newer JDKs are also supported).
- Android SDK: `platform-tools`, `build-tools/36.1.0`, `platforms/android-36`, `cmdline-tools/latest`,
  `ndk/29.0.14206865`, `cmake/3.22.1`. The exact versions change per Godot release, so always follow the
  docs page for the pinned version.
- **4.8:** *Project > Setup Android Build...* downloads and configures the Android SDK and Java into a
  Godot-specific location. This is the easiest path on a fresh machine.
- Otherwise set Editor Settings > Export > Android > **Java SDK Path** and **Android SDK Path** (must
  contain `platform-tools/adb`).

### Keystores

- **Debug:** Godot can generate or use the standard Android debug keystore. Env vars:
  `GODOT_ANDROID_KEYSTORE_DEBUG_PATH`, `GODOT_ANDROID_KEYSTORE_DEBUG_USER`,
  `GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD`.
- **Release / upload key:**
  `keytool -v -genkey -keystore fantasywave.keystore -alias fantasywave -keyalg RSA -validity 10000`
  - In the preset, fill in `keystore/release`, `keystore/release_user` (the alias) and
    `keystore/release_password`. The docs note the keystore and key passwords currently need to be the
    same, and that letters and digits only is safest.
  - On CI use `GODOT_ANDROID_KEYSTORE_RELEASE_PATH` / `_USER` / `_PASSWORD`.
  - **Back the keystore up in two places outside git.** With Play App Signing, this is your *upload* key.
    Google holds the app signing key, so a lost upload key can be reset, but plan as if it can't.

### Gradle build and AAB

- Google Play requires **AAB** for new apps, which requires a **Gradle build**:
  1. *Project > Install Android Build Template...* creates `res://android/build` (commit it if you modify
     it, otherwise you can regenerate it).
  2. In the preset: `gradle_build/use_gradle_build = true`, `gradle_build/export_format = AAB`.
  3. Uncheck **Export With Debug** for release.
- Gradle builds are also needed for **Android plugins** (billing, AdMob). Plugins are Android "v2"
  plugins: AAR files plus an `EditorExportPlugin` script. Since 4.2 they're enabled like any editor
  plugin in Project Settings > Plugins.
- Useful preset options: `architectures/arm64-v8a` (ship this; add `armeabi-v7a` only for very old
  devices; x86_64 for emulators), `gradle_build/min_sdk` and `gradle_build/target_sdk` (Play's target
  API requirement rises every year, so check the Play Console), `screen/immersive_mode`,
  `screen/edge_to_edge`, `permissions/vibrate`, plus the splash screen options added in 4.7.
- 4.7 made **GABE** (Godot Android Build Environment) stable, which runs Gradle builds from the Android
  editor. 4.8 can also export the game as an **AAR** library to embed in another Android app (not
  needed by us).
- Recent Google Play policy requires **16 KB memory page support** for native libraries. Official
  templates of current Godot versions handle this, but third-party plugin `.so` files must comply too.
  Check this when you add plugins.

### Testing on device

- Enable Developer options and USB debugging on the phone. Check `adb devices`.
- **One-click deploy:** the Android icon at the top right of the editor exports a debug build and runs
  it. Use *Debug > Deploy with Remote Debug* to connect the profiler. Wireless: `adb pair` / `adb
  connect` on the same Wi-Fi.
- 4.6 added a **scrcpy** option that mirrors the running app to the desktop.
- Logs: `adb logcat -s godot`.
- Internal testing track in the Play Console for real billing tests (license testers).

## 3. iOS

- Requires **macOS + Xcode** and an Apple Developer account. The App Store requires recent Xcode and SDK
  versions, so check Apple's current requirements.
- Preset: `application/app_store_team_id` (the 10-character Team ID, not your name) and
  `application/bundle_identifier` (reverse-DNS, for example `com.yourstudio.warband`). Blank values block
  export.
- **Export Project** produces an Xcode project. Open `<name>.xcodeproj`, choose signing, and build or
  archive from Xcode. Avoid spaces in names.
- **One-click deploy** to a connected or paired iPhone works from the editor once Xcode is signed in, the
  device is in developer mode, and you've built each new bundle ID once in Xcode to create a
  provisioning profile.
- The iOS simulator supports only the **Compatibility** renderer. Use a real device for Mobile renderer
  testing. Apple Silicon Macs can run iOS builds natively.
- Faster iteration: link the Godot project folder into the exported Xcode project (*Reference files in
  place*, add a `godot_path` Info.plist key) so you don't re-export for script changes. See the docs.
- iOS plugins: `.gdip` descriptor plus `.xcframework` in `res://ios/plugins/` (enabled in the iOS
  preset's Plugins section). Newer plugins may ship as GDExtensions instead.
- **App Tracking Transparency:** if ads use IDFA, show the ATT prompt (via the ad plugin or UMP) before
  loading ads, and set `NSUserTrackingUsageDescription`.

## 4. In-app purchases

### Android: GodotGooglePlayBilling (first-party, Godot SDK integrations)

- Repo: `godot-sdk-integrations/godot-google-play-billing`. The latest GitHub release is **3.3.0 (July
  2026)**, and the master branch supports Godot 4.2+.
- Install the addon into `res://addons/`, enable it in Project Settings > Plugins, and use a Gradle
  build.
- API: the addon ships `BillingClient.gd` (`class_name BillingClient extends Node`). It wraps the
  `GodotGooglePlayBilling` JNI singleton, and its methods are **safe no-ops on PC** (no singleton
  present), so the same code runs in the prototype.
- Response dictionaries (from the plugin's Kotlin source): `response_code`, `purchases` (each with
  `purchase_token`, `purchase_state`, `is_acknowledged`, `product_ids`, `order_id`, …) and
  `product_details` (each with `product_id`, `title`,
  `one_time_purchase_offer_details_list[].formatted_price`, …). `purchase_state` uses Android's raw
  values: 0 = unspecified, **1 = purchased**, 2 = pending.

```gdscript
extends Node
# Autoload "Store" (Android path). Non-consumables: expansions, supporter pack, cosmetics.

signal ownership_changed(product_id: String, is_owned: bool)

const PRODUCTS: PackedStringArray = ["supporter_pack", "realm_dwarven_mines", "hero_paladin"]
const ANDROID_PURCHASED: int = 1   # com.android.billingclient Purchase.PurchaseState.PURCHASED

var owned: Dictionary[String, bool] = {}
var prices: Dictionary[String, String] = {}

var _billing: BillingClient


func _ready() -> void:
	_billing = BillingClient.new()
	add_child(_billing)
	_billing.connected.connect(_on_connected)
	_billing.connect_error.connect(func(code: int, msg: String) -> void:
		push_warning("Billing connect error %d: %s" % [code, msg]))
	_billing.query_product_details_response.connect(_on_product_details)
	_billing.query_purchases_response.connect(_on_purchases)
	_billing.on_purchase_updated.connect(_on_purchases)
	_billing.start_connection()


func _on_connected() -> void:
	_billing.query_product_details(PRODUCTS, BillingClient.ProductType.INAPP)
	_billing.query_purchases(BillingClient.ProductType.INAPP)   # restores ownership on every launch


func buy(product_id: String) -> void:
	var result: Dictionary = _billing.purchase(product_id)
	if int(result.get("response_code", -1)) != BillingClient.BillingResponseCode.OK:
		push_warning("Purchase flow failed to start: %s" % result)


func _on_product_details(response: Dictionary) -> void:
	for d: Dictionary in response.get("product_details", []):
		var offers: Variant = d.get("one_time_purchase_offer_details_list")
		if offers is Array and not (offers as Array).is_empty():
			prices[d["product_id"]] = (offers as Array)[0].get("formatted_price", "")


func _on_purchases(response: Dictionary) -> void:
	if int(response.get("response_code", -1)) != BillingClient.BillingResponseCode.OK:
		return
	for p: Dictionary in response.get("purchases", []):
		if int(p.get("purchase_state", 0)) != ANDROID_PURCHASED:
			continue   # PENDING must not unlock anything yet
		for id: String in p.get("product_ids", []):
			if not owned.get(id, false):
				owned[id] = true
				ownership_changed.emit(id, true)
		if not bool(p.get("is_acknowledged", false)):
			_billing.acknowledge_purchase(String(p.get("purchase_token", "")))   # unacknowledged = auto-refund after 3 days
```

Read the plugin's `api/signals.html` for the version you install. The field names above match the 3.x
source as of mid-2026.

- **Non-consumables:** call `acknowledge_purchase`. **Consumables** (we have none by design): call
  `consume_purchase`.
- Server-side receipt validation is optional for a cosmetic-only game. Client-side is acceptable at our
  scale.
- Alternatives: *AndroidIAPP* (code-with-max, Play Billing v8, Godot 4.6+), and *godot-iap* (see below).

### iOS: StoreKit

- The legacy `godot-ios-plugins` "inappstore" plugin uses **StoreKit 1**, which Apple has deprecated, so
  avoid it for new work.
- Options that support **StoreKit 2** (all third-party, MIT, verify their maintenance status before
  committing):
  - **godot-iap** (hyochan / OpenIAP): cross-platform, StoreKit 2 on iOS **and** Play Billing v8 on
    Android behind one API, Godot 4.3+. It's attractive for a small team (one code path), and is the
    current recommendation to **evaluate first**.
  - "Godot iOS plugin for In-App purchase" (hrk4649, Swift / StoreKit, 4.6-compatible builds).
  - "Godot StoreKit" (StoreKit 2 plugin, asset library).
- Implement **Restore Purchases** (an App Store requirement for non-consumables) in the settings screen.
- Test with sandbox testers and a StoreKit configuration file in Xcode.

### Store abstraction

Hide both behind `Store` (autoload) with `signal ownership_changed(product_id: String, owned: bool)`,
`buy(id)`, `restore()` and `price_text(id)`. Add a **fake store** backend for the PC prototype and tests
(owns everything, or reads a debug toggle).

## 5. Ads (rewarded only)

- **Poing Studios AdMob plugin** (`poingstudios/godot-admob-plugin`, MIT) is the de-facto standard. Its
  README lists **Godot 4.5.0+**, and the latest release is **v5.1.0 (Sept 2026)**. Check the releases page
  for 4.8 compatibility before you upgrade. Install it from AssetLib, enable it in Plugins, and let it
  download the native Android and iOS dependencies (*Project > Tools > AdMob Manager* if the automatic
  download fails). It needs a Gradle build on Android.
- It includes the **UMP** consent flow (`ConsentInformation`, `ConsentForm`), which is required for
  EEA/UK users. Run consent **before** `MobileAds.initialize()` loads ads.
- Rewarded flow (API per the plugin README; verify exact names against the version you install):

```gdscript
extends Node
# Autoload "Ads": optional rewarded ads only (revive, double gold).

signal reward_granted(kind: StringName)

const TEST_REWARDED_ANDROID: String = "ca-app-pub-3940256099942544/5224354917"   # Google test unit
const TEST_REWARDED_IOS: String = "ca-app-pub-3940256099942544/1712485313"

var _rewarded: RewardedAd
var _pending_kind: StringName = &""
var _load_cb := RewardedAdLoadCallback.new()
var _reward_listener := OnUserEarnedRewardListener.new()


func _ready() -> void:
	if not (OS.get_name() in ["Android", "iOS"]):
		return
	MobileAds.initialize()   # after UMP consent has been gathered
	_load_cb.on_ad_loaded = func(ad: RewardedAd) -> void:
		_rewarded = ad
	_load_cb.on_ad_failed_to_load = func(err: LoadAdError) -> void:
		push_warning(err.message)
	_reward_listener.on_user_earned_reward = func(_item: RewardedItem) -> void:
		reward_granted.emit(_pending_kind)
	preload_rewarded()


func preload_rewarded() -> void:
	var unit_id: String = TEST_REWARDED_ANDROID if OS.get_name() == "Android" else TEST_REWARDED_IOS
	RewardedAdLoader.new().load(unit_id, AdRequest.new(), _load_cb)


func is_ready() -> bool:
	return _rewarded != null


func show_rewarded(kind: StringName) -> void:
	if _rewarded == null:
		return
	_pending_kind = kind
	_rewarded.show(_reward_listener)
	# After the ad is dismissed (FullScreenContentCallback.on_ad_dismissed_full_screen_content),
	# call _rewarded.destroy(), set it to null, and preload_rewarded() for the next one.
```

This follows the plugin's `docs/ad_formats/rewarded.md` (v5.1.0, Sept 2026). The script references
plugin classes, so it **only parses when the AdMob plugin is installed**. Keep it out of the PC
prototype, or put it behind a `Store`/`Ads` interface with a fake implementation for desktop. Always
call `destroy()` on ad objects you're done with, or they leak on the native side.

- Only grant the reward from the *earned reward* callback, never on ad close.
- Always use Google's **test ad unit IDs** during development. Clicking real ads on your own device can
  get the AdMob account banned.
- Pause the game (`get_tree().paused = true`) while the ad is showing, and mute audio buses.
- Other options: AppLovin MAX or Unity LevelPlay community plugins (less mature for Godot), or Godot's
  own Android/iOS plugin APIs to wrap any SDK yourself (more work).

## 6. Store checklist (both)

- [ ] Release build without debug, signed with the release keystore (Android) or distribution certificate
      (iOS).
- [ ] App icons (adaptive icon foreground and background on Android) and splash (4.7+ Android splash
      options).
- [ ] Privacy policy URL, data safety form (Play) and privacy nutrition labels (Apple), covering the
      AdMob SDK's data collection.
- [ ] Age rating questionnaire. Fantasy combat, no loot boxes.
- [ ] Restore purchases works. Purchases persist across reinstalls (they come from the store, not just
      the save file).
- [ ] Crash and ANR check in the Play Console pre-launch report.

## Sources

- https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html
- https://docs.godotengine.org/en/stable/tutorials/export/android_gradle_build.html
- https://docs.godotengine.org/en/stable/classes/class_editorexportplatformandroid.html
- https://docs.godotengine.org/en/stable/tutorials/platform/android/android_plugin.html
- https://docs.godotengine.org/en/stable/tutorials/platform/android/android_in_app_purchases.html
- https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_ios.html
- https://docs.godotengine.org/en/stable/tutorials/platform/ios/ios_plugin.html
- https://docs.godotengine.org/en/stable/tutorials/export/one-click_deploy.html
- https://github.com/godot-sdk-integrations/godot-google-play-billing
- https://godot-sdk-integrations.github.io/godot-google-play-billing/quickstart.html
- https://github.com/poingstudios/godot-admob-plugin
- https://hyochan.github.io/godot-iap
- https://godotengine.org/asset-library/asset/4096 (Godot StoreKit)
- https://godotengine.org/asset-library/asset/4709 (Godot iOS plugin for In-App purchase)
- https://github.com/code-with-max/godot-google-play-iapp
- https://forum.godotengine.org/t/ios-in-app-purchase-godot-4-4/106649 (StoreKit 1 limitation of legacy plugin)
- https://godotengine.org/releases/4.6/ (scrcpy, GABE)
- https://godotengine.org/releases/4.7/ (GABE stable, Android splash, per-platform templates)
- https://godotengine.org/releases/4.8/ (Android SDK manager, AAR export)
- https://developers.google.com/admob/android/test-ads
