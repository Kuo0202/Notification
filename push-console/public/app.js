import { initializeApp } from "https://www.gstatic.com/firebasejs/11.10.0/firebase-app.js";
import {
  getAuth,
  GoogleAuthProvider,
  onAuthStateChanged,
  signInWithPopup,
  signOut,
} from "https://www.gstatic.com/firebasejs/11.10.0/firebase-auth.js";

const config = window.PUSH_CONSOLE_FIREBASE_CONFIG;
const apiEndpoint = window.PUSH_CONSOLE_API_ENDPOINT ?? "/api/send";
const successfulFormatsEndpoint = "/api/formats";
const setupNotice = document.querySelector("#setup-notice");
const LEGACY_SUCCESSFUL_FORMATS_STORAGE_KEY = "notificationtest.push-console.successful-formats.v1";

const APPLE_REQUEST_DOC = "https://developer.apple.com/documentation/usernotifications/sending-notification-requests-to-apns";
const APPLE_PAYLOAD_DOC = "https://developer.apple.com/documentation/usernotifications/generating-a-remote-notification";
const FIREBASE_ANDROID_DOC = "https://firebase.google.com/docs/reference/admin/node/firebase-admin.messaging.androidconfig";
const FIREBASE_ANDROID_NOTIFICATION_DOC = "https://firebase.google.com/docs/reference/admin/node/firebase-admin.messaging.androidnotification";
const FIREBASE_ANDROID_FCM_OPTIONS_DOC = "https://firebase.google.com/docs/reference/admin/node/firebase-admin.messaging.androidfcmoptions";
const FIREBASE_LIGHT_SETTINGS_DOC = "https://firebase.google.com/docs/reference/admin/node/firebase-admin.messaging.lightsettings";
const FIREBASE_MESSAGE_DOC = "https://firebase.google.com/docs/cloud-messaging/send/v1-api";
const info = (english, chinese, source) => ({ english, chinese, source });

const APNS_HEADER_INFO = {
  "apns-id": info("A canonical UUID that uniquely identifies the notification. APNs creates and returns one if you omit it.", "通知的 canonical UUID；未提供時，APNs 會自行建立並在回應中傳回。", APPLE_REQUEST_DOC),
  "apns-expiration": info("A UNIX-epoch expiry time in seconds. A nonzero value asks APNs to store and retry; 0 requests a single delivery attempt without storage.", "以秒表示的 UNIX epoch 到期時間。非 0 時請 APNs 暫存並重試；0 表示只嘗試傳送一次、不保存。", APPLE_REQUEST_DOC),
  "apns-priority": info("The delivery priority: 10 requests immediate delivery, 5 respects device power, and 1 prioritizes device power above all other delivery factors.", "傳送優先權：10 請求立即傳送；5 會考量裝置電力；1 則將裝置省電置於其他傳送因素之前。", APPLE_REQUEST_DOC),
  "apns-topic": info("The notification topic, generally your app's bundle ID or App ID. Some push types require a topic suffix.", "通知主題，通常是 App 的 bundle ID／App ID；部分推播類型必須使用帶後綴的 topic。", APPLE_REQUEST_DOC),
  "apns-collapse-id": info("An identifier that lets APNs collapse related notifications. The value must be no more than 64 bytes.", "讓 APNs 合併相關通知的識別碼；值不可超過 64 bytes。", APPLE_REQUEST_DOC),
  "apns-push-type": info("The push type must accurately match the payload. A mismatch can cause an error, delay, or dropped delivery.", "推播類型必須與 payload 相符；不符可能造成錯誤、延遲或被丟棄。", APPLE_REQUEST_DOC),
};

const APS_INFO = {
  alert: info("Information used to display an alert. It can be a string or a dictionary of alert fields.", "顯示通知警示的內容；可使用單一字串或 alert 欄位字典。", APPLE_PAYLOAD_DOC),
  badge: info("The number to display as the app icon badge. Set it to 0 to remove the badge.", "顯示在 App 圖示上的 badge 數字；設為 0 可移除 badge。", APPLE_PAYLOAD_DOC),
  sound: info("The name of the sound file to play, or a dictionary describing a critical sound.", "要播放的聲音檔名，或描述 critical sound 的字典。", APPLE_PAYLOAD_DOC),
  "thread-id": info("An identifier used to group notifications for your app.", "用來將 App 通知分組的識別碼。", APPLE_PAYLOAD_DOC),
  category: info("The identifier of a notification category your app registered.", "App 已註冊的通知 category 識別碼。", APPLE_PAYLOAD_DOC),
  "content-available": info("Set to 1 for a background notification that gives the app an opportunity to refresh content.", "設為 1，表示背景通知；系統會給 App 更新內容的機會。", APPLE_PAYLOAD_DOC),
  "mutable-content": info("Set to 1 to allow a notification service app extension to modify the notification before delivery.", "設為 1，允許 Notification Service Extension 在遞送前修改通知。", APPLE_PAYLOAD_DOC),
  "target-content-id": info("An identifier that lets the system choose the target window or scene to bring forward.", "讓系統選擇要帶到前景的目標視窗或 scene 的識別碼。", APPLE_PAYLOAD_DOC),
  "interruption-level": info("The importance and delivery timing: passive, active, time-sensitive, or critical.", "通知的重要性與遞送時機：passive、active、time-sensitive 或 critical。", APPLE_PAYLOAD_DOC),
  "relevance-score": info("A score from 0 to 1 that helps the system sort notification summaries. A higher score is more likely to be featured.", "0 到 1 的分數，協助系統排序通知摘要；分數越高越可能被優先顯示。", APPLE_PAYLOAD_DOC),
  "filter-criteria": info("Criteria the system evaluates to determine whether it displays the notification in the current Focus.", "系統會用此條件判斷是否在目前的 Focus 中顯示通知。", APPLE_PAYLOAD_DOC),
  "stale-date": info("The UNIX timestamp when a Live Activity becomes stale or out of date.", "Live Activity 變成過期或資料陳舊時的 UNIX timestamp。", APPLE_PAYLOAD_DOC),
  "content-state": info("The dynamic content state for a Live Activity update.", "Live Activity 更新所使用的動態內容狀態。", APPLE_PAYLOAD_DOC),
  timestamp: info("The UNIX timestamp for a Live Activity event.", "Live Activity 事件的 UNIX timestamp。", APPLE_PAYLOAD_DOC),
  event: info("The Live Activity event type, such as start, update, or end.", "Live Activity 的事件類型，例如 start、update 或 end。", APPLE_PAYLOAD_DOC),
  "dismissal-date": info("The UNIX timestamp at which the system dismisses an ended Live Activity.", "系統移除已結束 Live Activity 時使用的 UNIX timestamp。", APPLE_PAYLOAD_DOC),
  "attributes-type": info("The fully qualified type name for ActivityAttributes when remotely starting a Live Activity.", "遠端啟動 Live Activity 時所用的 ActivityAttributes 完整型別名稱。", APPLE_PAYLOAD_DOC),
  attributes: info("The static ActivityAttributes values for a remotely started Live Activity.", "遠端啟動 Live Activity 時使用的靜態 ActivityAttributes 值。", APPLE_PAYLOAD_DOC),
};

const ALERT_INFO = {
  title: info("The title of the alert.", "通知警示的標題。", APPLE_PAYLOAD_DOC),
  subtitle: info("The subtitle of the alert.", "通知警示的副標題。", APPLE_PAYLOAD_DOC),
  body: info("The body text of the alert.", "通知警示的內文。", APPLE_PAYLOAD_DOC),
  "launch-image": info("The name of a launch image or storyboard file to show when the user opens the app from the notification.", "使用者由通知開啟 App 時，要顯示的啟動圖片或 storyboard 檔名。", APPLE_PAYLOAD_DOC),
  "title-loc-key": info("The key for a localized title string.", "本地化標題字串的 key。", APPLE_PAYLOAD_DOC),
  "title-loc-args": info("Arguments that substitute into the localized title string.", "替換本地化標題字串中預留位置的引數。", APPLE_PAYLOAD_DOC),
  "subtitle-loc-key": info("The key for a localized subtitle string.", "本地化副標題字串的 key。", APPLE_PAYLOAD_DOC),
  "subtitle-loc-args": info("Arguments that substitute into the localized subtitle string.", "替換本地化副標題字串中預留位置的引數。", APPLE_PAYLOAD_DOC),
  "loc-key": info("The key for a localized alert body string.", "本地化通知內文字串的 key。", APPLE_PAYLOAD_DOC),
  "loc-args": info("Arguments that substitute into the localized alert body string.", "替換本地化通知內文字串中預留位置的引數。", APPLE_PAYLOAD_DOC),
};

const CRITICAL_SOUND_INFO = {
  critical: info("Set to 1 to indicate a critical sound. Critical alerts require Apple's entitlement.", "設為 1 表示 critical sound；critical alert 必須取得 Apple entitlement。", APPLE_PAYLOAD_DOC),
  name: info("The sound file name, or default for the system sound.", "聲音檔名；使用 default 可播放系統預設音效。", APPLE_PAYLOAD_DOC),
  volume: info("The sound volume from 0 to 1.", "音量，範圍為 0 到 1。", APPLE_PAYLOAD_DOC),
};

const ANDROID_CONFIG_INFO = info("Android-specific options that can be included in an FCM Message, such as priority, TTL, notification, and FCM options.", "可包含在 FCM Message 中的 Android 專屬設定，例如 priority、TTL、notification 與 FCM options。", FIREBASE_ANDROID_DOC);
const CUSTOM_PUSH_BODY_INFO = info("A message can include application-defined data fields. FCM data values are strings; this console serializes object and array values to JSON strings before sending.", "訊息可包含 App 自訂的 data 欄位；FCM data 的 value 需為字串。此 Console 會在送出前，將 object 與 array 自動序列化為 JSON 字串。", FIREBASE_MESSAGE_DOC);

const ANDROID_CONFIG_FIELD_INFO = {
  bandwidthConstrainedOk: info("Whether delivery is allowed while the device is on a bandwidth-constrained network.", "是否允許在裝置處於頻寬受限網路時遞送訊息。", FIREBASE_ANDROID_DOC),
  collapseKey: info("An identifier for a group of collapsible messages. At most four different collapse keys can be active at once.", "可合併訊息群組的識別碼；同時最多四個不同的 collapse key 可處於作用中。", FIREBASE_ANDROID_DOC),
  data: info("Android-only data fields. Every value must be a string; when present, these fields override the top-level Message data.", "僅供 Android 使用的 data 欄位。每個 value 都必須是字串；設定後會覆寫最上層 Message data，也就是 CustomPushBody。", FIREBASE_ANDROID_DOC),
  directBootOk: info("Whether delivery is allowed while the device is in Direct Boot mode.", "是否允許在裝置處於 Direct Boot 模式時遞送訊息。", FIREBASE_ANDROID_DOC),
  priority: info("The FCM delivery priority. It must be either high or normal.", "FCM 的遞送優先權，僅可為 high 或 normal。", FIREBASE_ANDROID_DOC),
  restrictedPackageName: info("The Android package name that a registration token must match to receive the message.", "註冊 token 必須符合的 Android package name，才可收到此訊息。", FIREBASE_ANDROID_DOC),
  restrictedSatelliteOk: info("Whether delivery is allowed over a restricted satellite network.", "是否允許在受限衛星網路上遞送訊息。", FIREBASE_ANDROID_DOC),
  ttl: info("How long FCM keeps an undelivered message, expressed in milliseconds in the Admin SDK.", "FCM 對離線裝置保留未遞送訊息的時間；Admin SDK 使用毫秒。", FIREBASE_ANDROID_DOC),
};

const ANDROID_NOTIFICATION_FIELD_INFO = {
  body: info("The Android notification body. It overrides the basic notification body when both are set.", "Android 通知內文；同時設定基本 notification 時會覆寫其 body。", FIREBASE_ANDROID_NOTIFICATION_DOC),
  bodyLocArgs: info("Resource keys substituted into the format specifiers in bodyLocKey.", "要代入 bodyLocKey 格式預留位置的資源 key 陣列。", FIREBASE_ANDROID_NOTIFICATION_DOC),
  bodyLocKey: info("The app string-resource key used to localize the notification body.", "用於本地化通知內文的 App string resource key。", FIREBASE_ANDROID_NOTIFICATION_DOC),
  channelId: info("The Android O+ notification channel ID. The app must already have created this channel.", "Android O 以上的通知 channel ID；App 必須已先建立此 channel。", FIREBASE_ANDROID_NOTIFICATION_DOC),
  clickAction: info("An action that launches an activity with a matching intent filter after the user taps the notification.", "使用者點擊通知時，啟動具有相符 intent filter 的 activity action。", FIREBASE_ANDROID_NOTIFICATION_DOC),
  color: info("The notification icon color in #rrggbb format.", "通知圖示顏色，格式為 #rrggbb。", FIREBASE_ANDROID_NOTIFICATION_DOC),
  defaultLightSettings: info("When true, uses Android's default LED light settings. Explicit lightSettings takes precedence when both are set.", "為 true 時使用 Android 預設 LED 設定；若同時指定 lightSettings，則以自訂設定為優先。", FIREBASE_ANDROID_NOTIFICATION_DOC),
  defaultSound: info("When true, uses Android's default notification sound.", "為 true 時使用 Android 預設通知音效。", FIREBASE_ANDROID_NOTIFICATION_DOC),
  defaultVibrateTimings: info("When true, uses Android's default vibration pattern. It overrides custom vibrateTimingsMillis.", "為 true 時使用 Android 預設震動模式，並會覆寫自訂 vibrateTimingsMillis。", FIREBASE_ANDROID_NOTIFICATION_DOC),
  eventTimestamp: info("The absolute time when the event occurred; notifications can be sorted by this time.", "事件實際發生的絕對時間；通知面板可依這個時間排序。", FIREBASE_ANDROID_NOTIFICATION_DOC),
  icon: info("The drawable resource name for the Android notification icon.", "Android 通知圖示的 drawable resource 名稱。", FIREBASE_ANDROID_NOTIFICATION_DOC),
  imageUrl: info("The URL of an image to display in the Android notification.", "要在 Android 通知顯示的圖片 URL。", FIREBASE_ANDROID_NOTIFICATION_DOC),
  lightSettings: info("LED blink color and rate settings, when an LED is available on the device.", "裝置具備 LED 時所用的 LED 閃爍顏色與頻率設定。", FIREBASE_ANDROID_NOTIFICATION_DOC),
  localOnly: info("A hint that this notification is relevant only to the current device and should not be bridged to remote displays.", "提示此通知只與目前裝置相關，不應轉送到 Wear OS 等遠端顯示裝置。", FIREBASE_ANDROID_NOTIFICATION_DOC),
  notificationCount: info("The number of items represented by this notification, for launchers that support badge counts.", "此通知代表的項目數量，供支援 badge count 的 launcher 顯示。", FIREBASE_ANDROID_NOTIFICATION_DOC),
  priority: info("The client-side display priority. This is different from AndroidConfig.priority, which controls FCM delivery timing.", "用戶端顯示優先權；與控制 FCM 遞送時機的 AndroidConfig.priority 不同。", FIREBASE_ANDROID_NOTIFICATION_DOC),
  proxy: info("Whether notification proxying is allowed, denied, or only attempted when priority is lowered.", "通知是否允許 proxy、拒絕 proxy，或僅在優先權被降低時嘗試 proxy。", FIREBASE_ANDROID_NOTIFICATION_DOC),
  sound: info("The sound file name to play when the device receives the notification.", "裝置收到通知時要播放的聲音檔名。", FIREBASE_ANDROID_NOTIFICATION_DOC),
  sticky: info("When true, the notification stays in the panel after the user taps it.", "為 true 時，使用者點擊後通知仍保留在通知面板。", FIREBASE_ANDROID_NOTIFICATION_DOC),
  tag: info("An identifier that replaces an existing notification with the same tag.", "用來取代通知欄中相同 tag 既有通知的識別碼。", FIREBASE_ANDROID_NOTIFICATION_DOC),
  ticker: info("Ticker text sent to accessibility services; before Android 5.0 it was also shown in the status bar.", "傳給無障礙服務的 ticker 文字；Android 5.0 前也會顯示在狀態列。", FIREBASE_ANDROID_NOTIFICATION_DOC),
  title: info("The Android notification title. It overrides the basic notification title when both are set.", "Android 通知標題；同時設定基本 notification 時會覆寫其 title。", FIREBASE_ANDROID_NOTIFICATION_DOC),
  titleLocArgs: info("Resource keys substituted into the format specifiers in titleLocKey.", "要代入 titleLocKey 格式預留位置的資源 key 陣列。", FIREBASE_ANDROID_NOTIFICATION_DOC),
  titleLocKey: info("The app string-resource key used to localize the notification title.", "用於本地化通知標題的 App string resource key。", FIREBASE_ANDROID_NOTIFICATION_DOC),
  vibrateTimingsMillis: info("The vibration pattern in milliseconds. Values alternate between time off and time on.", "震動模式，單位毫秒；數值會交替表示關閉與開啟震動的時間。", FIREBASE_ANDROID_NOTIFICATION_DOC),
  visibility: info("The lock-screen visibility: private, public, or secret.", "鎖定畫面的可見度：private、public 或 secret。", FIREBASE_ANDROID_NOTIFICATION_DOC),
};

const ANDROID_FCM_OPTIONS_INFO = {
  analyticsLabel: info("The label associated with this message's Android analytics data.", "與此訊息 Android Analytics 資料關聯的標籤。", FIREBASE_ANDROID_FCM_OPTIONS_DOC),
};

const LIGHT_SETTINGS_INFO = {
  color: info("Required LED color in #rrggbb or #rrggbbaa format.", "必填的 LED 顏色，格式為 #rrggbb 或 #rrggbbaa。", FIREBASE_LIGHT_SETTINGS_DOC),
  lightOnDurationMillis: info("Required LED on duration in milliseconds; together with off duration it defines blink rate.", "必填的 LED 亮起時間（毫秒）；與熄滅時間一起決定閃爍頻率。", FIREBASE_LIGHT_SETTINGS_DOC),
  lightOffDurationMillis: info("Required LED off duration in milliseconds; together with on duration it defines blink rate.", "必填的 LED 熄滅時間（毫秒）；與亮起時間一起決定閃爍頻率。", FIREBASE_LIGHT_SETTINGS_DOC),
};

const ANDROID_CONFIG_DEFINITIONS = [
  { key: "bandwidthConstrainedOk", hint: "Boolean；頻寬受限網路仍可遞送", type: "boolean", info: ANDROID_CONFIG_FIELD_INFO.bandwidthConstrainedOk },
  { key: "collapseKey", hint: "String；相同 key 可合併未遞送訊息", type: "text", placeholder: "sync-state", info: ANDROID_CONFIG_FIELD_INFO.collapseKey },
  { key: "data", hint: "String dictionary JSON；會覆寫 CustomPushBody（僅 Android）", type: "json", jsonShape: "string-object", placeholder: "{\n  \"android_only\": \"true\"\n}", info: ANDROID_CONFIG_FIELD_INFO.data },
  { key: "directBootOk", hint: "Boolean；Direct Boot 模式可遞送", type: "boolean", info: ANDROID_CONFIG_FIELD_INFO.directBootOk },
  { key: "priority", hint: "FCM 遞送優先權；high / normal", type: "select", options: ["high", "normal"], info: ANDROID_CONFIG_FIELD_INFO.priority },
  { key: "restrictedPackageName", hint: "String；Android package name", type: "text", placeholder: "com.example.app", info: ANDROID_CONFIG_FIELD_INFO.restrictedPackageName },
  { key: "restrictedSatelliteOk", hint: "Boolean；受限衛星網路可遞送", type: "boolean", info: ANDROID_CONFIG_FIELD_INFO.restrictedSatelliteOk },
  { key: "ttl", hint: "Number；毫秒，0 至 2,419,200,000（4 週）", type: "number", min: "0", max: "2419200000", step: "1", placeholder: "3600000", info: ANDROID_CONFIG_FIELD_INFO.ttl },
];

const ANDROID_NOTIFICATION_DEFINITIONS = [
  { key: "title", hint: "String；Android 通知標題", type: "text", info: ANDROID_NOTIFICATION_FIELD_INFO.title },
  { key: "body", hint: "String；Android 通知內文", type: "text", info: ANDROID_NOTIFICATION_FIELD_INFO.body },
  { key: "icon", hint: "String；drawable resource 名稱", type: "text", placeholder: "ic_stat_name", info: ANDROID_NOTIFICATION_FIELD_INFO.icon },
  { key: "color", hint: "String；#rrggbb", type: "text", placeholder: "#4285F4", info: ANDROID_NOTIFICATION_FIELD_INFO.color },
  { key: "sound", hint: "String；default 或 res/raw 檔名", type: "text", placeholder: "default", info: ANDROID_NOTIFICATION_FIELD_INFO.sound },
  { key: "tag", hint: "String；相同 tag 可取代既有通知", type: "text", info: ANDROID_NOTIFICATION_FIELD_INFO.tag },
  { key: "clickAction", hint: "String；相符 Intent Filter 的 action", type: "text", placeholder: "OPEN_ORDER", info: ANDROID_NOTIFICATION_FIELD_INFO.clickAction },
  { key: "bodyLocKey", hint: "String；body 本地化 resource key", type: "text", info: ANDROID_NOTIFICATION_FIELD_INFO.bodyLocKey },
  { key: "bodyLocArgs", hint: "String array JSON", type: "json", jsonShape: "string-array", placeholder: "[\"Alice\", \"3\"]", info: ANDROID_NOTIFICATION_FIELD_INFO.bodyLocArgs },
  { key: "titleLocKey", hint: "String；title 本地化 resource key", type: "text", info: ANDROID_NOTIFICATION_FIELD_INFO.titleLocKey },
  { key: "titleLocArgs", hint: "String array JSON", type: "json", jsonShape: "string-array", placeholder: "[\"Alice\"]", info: ANDROID_NOTIFICATION_FIELD_INFO.titleLocArgs },
  { key: "channelId", hint: "String；App 已建立的 Android O+ channel", type: "text", placeholder: "marketing", info: ANDROID_NOTIFICATION_FIELD_INFO.channelId },
  { key: "ticker", hint: "String；無障礙 ticker 文字", type: "text", info: ANDROID_NOTIFICATION_FIELD_INFO.ticker },
  { key: "sticky", hint: "Boolean；點擊後仍保留通知", type: "boolean", info: ANDROID_NOTIFICATION_FIELD_INFO.sticky },
  { key: "eventTimestamp", hint: "日期／時間；瀏覽器時區會自動轉成 RFC 3339", type: "datetime", info: ANDROID_NOTIFICATION_FIELD_INFO.eventTimestamp },
  { key: "localOnly", hint: "Boolean；不建議轉送到 Wear OS 等裝置", type: "boolean", info: ANDROID_NOTIFICATION_FIELD_INFO.localOnly },
  { key: "priority", hint: "顯示優先權；不是 FCM 遞送優先權", type: "select", options: ["min", "low", "default", "high", "max"], info: ANDROID_NOTIFICATION_FIELD_INFO.priority },
  { key: "defaultSound", hint: "Boolean；使用 Android 預設音效", type: "boolean", info: ANDROID_NOTIFICATION_FIELD_INFO.defaultSound },
  { key: "defaultVibrateTimings", hint: "Boolean；使用 Android 預設震動", type: "boolean", info: ANDROID_NOTIFICATION_FIELD_INFO.defaultVibrateTimings },
  { key: "vibrateTimingsMillis", hint: "Number array JSON；毫秒，off/on 交替", type: "json", jsonShape: "number-array", placeholder: "[0, 300, 150, 300]", info: ANDROID_NOTIFICATION_FIELD_INFO.vibrateTimingsMillis },
  { key: "defaultLightSettings", hint: "Boolean；使用 Android 預設 LED 設定", type: "boolean", info: ANDROID_NOTIFICATION_FIELD_INFO.defaultLightSettings },
  { key: "visibility", hint: "private / public / secret", type: "select", options: ["private", "public", "secret"], info: ANDROID_NOTIFICATION_FIELD_INFO.visibility },
  { key: "notificationCount", hint: "Number；支援時顯示為 badge count", type: "number", min: "0", step: "1", info: ANDROID_NOTIFICATION_FIELD_INFO.notificationCount },
  { key: "imageUrl", hint: "String；通知圖片 URL", type: "url", placeholder: "https://example.com/image.png", info: ANDROID_NOTIFICATION_FIELD_INFO.imageUrl },
  { key: "proxy", hint: "allow / deny / if_priority_lowered", type: "select", options: ["allow", "deny", "if_priority_lowered"], info: ANDROID_NOTIFICATION_FIELD_INFO.proxy },
];

const ANDROID_FCM_OPTIONS_DEFINITIONS = [
  { key: "analyticsLabel", hint: "String；Android analytics 標籤", type: "text", placeholder: "campaign_2026", info: ANDROID_FCM_OPTIONS_INFO.analyticsLabel },
];

const LIGHT_SETTINGS_DEFINITIONS = [
  { key: "color", hint: "必填；#rrggbb 或 #rrggbbaa", type: "text", placeholder: "#4285F4", info: LIGHT_SETTINGS_INFO.color },
  { key: "lightOnDurationMillis", hint: "必填；Number 毫秒", type: "number", min: "0", step: "1", placeholder: "300", info: LIGHT_SETTINGS_INFO.lightOnDurationMillis },
  { key: "lightOffDurationMillis", hint: "必填；Number 毫秒", type: "number", min: "0", step: "1", placeholder: "700", info: LIGHT_SETTINGS_INFO.lightOffDurationMillis },
];

const HEADER_DEFINITIONS = [
  { key: "apns-id", hint: "Canonical UUID；便於對照 APNs 回應", type: "text", placeholder: "123e4567-e89b-12d3-a456-426655440000", info: APNS_HEADER_INFO["apns-id"] },
  { key: "apns-expiration", hint: "未勾選即不帶；可選保留時間或自訂 Unix epoch 秒", type: "expiration", info: APNS_HEADER_INFO["apns-expiration"] },
  { key: "apns-priority", hint: "1、5 或 10", type: "select", options: ["1", "5", "10"], info: APNS_HEADER_INFO["apns-priority"] },
  { key: "apns-topic", hint: "App bundle ID 或對應 suffix topic", type: "text", placeholder: "com.tyk.NotificationTest", info: APNS_HEADER_INFO["apns-topic"] },
  { key: "apns-collapse-id", hint: "最多 64 bytes；相同值可合併通知", type: "text", placeholder: "order-123", info: APNS_HEADER_INFO["apns-collapse-id"] },
  { key: "apns-push-type", hint: "必須與 payload 匹配", type: "select", options: ["alert", "background", "complication", "controls", "fileprovider", "liveactivity", "location", "mdm", "pushtotalk", "voip", "widgets"], info: APNS_HEADER_INFO["apns-push-type"] },
];

const APS_DEFINITIONS = [
  { key: "badge", hint: "Number；0 可移除 badge", type: "number", info: APS_INFO.badge },
  { key: "thread-id", hint: "String；通知群組識別", type: "text", info: APS_INFO["thread-id"] },
  { key: "category", hint: "String；對應 App 註冊的 UNNotificationCategory", type: "text", info: APS_INFO.category },
  { key: "content-available", hint: "Number 1；背景更新，不能同時有 alert/badge/sound", type: "flag", info: APS_INFO["content-available"] },
  { key: "mutable-content", hint: "Number 1；觸發 Notification Service Extension", type: "flag", info: APS_INFO["mutable-content"] },
  { key: "target-content-id", hint: "String；要帶到前景的視窗識別", type: "text", info: APS_INFO["target-content-id"] },
  { key: "interruption-level", hint: "passive / active / time-sensitive / critical", type: "select", options: ["passive", "active", "time-sensitive", "critical"], info: APS_INFO["interruption-level"] },
  { key: "relevance-score", hint: "Number；一般通知 0 到 1", type: "number", step: "0.1", info: APS_INFO["relevance-score"] },
  { key: "filter-criteria", hint: "String；Focus filter 判斷條件", type: "text", info: APS_INFO["filter-criteria"] },
  { key: "stale-date", hint: "Number；Live Activity stale Unix timestamp", type: "number", info: APS_INFO["stale-date"] },
  { key: "content-state", hint: "Dictionary；Live Activity 動態狀態", type: "json", placeholder: "{\n  \"progress\": 50\n}", info: APS_INFO["content-state"] },
  { key: "timestamp", hint: "Number；Live Activity 事件 Unix timestamp", type: "number", info: APS_INFO.timestamp },
  { key: "event", hint: "start / update / end", type: "select", options: ["start", "update", "end"], info: APS_INFO.event },
  { key: "dismissal-date", hint: "Number；結束並移除 Live Activity 的 Unix timestamp", type: "number", info: APS_INFO["dismissal-date"] },
  { key: "attributes-type", hint: "String；遠端 start 的 ActivityAttributes 型別名稱", type: "text", info: APS_INFO["attributes-type"] },
  { key: "attributes", hint: "Dictionary；遠端 start 的 ActivityAttributes", type: "json", placeholder: "{\n  \"orderId\": \"123\"\n}", info: APS_INFO.attributes },
];

const ALERT_DEFINITIONS = [
  { key: "title", hint: "String", type: "text", info: ALERT_INFO.title },
  { key: "subtitle", hint: "String", type: "text", info: ALERT_INFO.subtitle },
  { key: "body", hint: "String", type: "text", info: ALERT_INFO.body },
  { key: "launch-image", hint: "String；App launch image 名稱", type: "text", info: ALERT_INFO["launch-image"] },
  { key: "title-loc-key", hint: "String；本地化 title key", type: "text", info: ALERT_INFO["title-loc-key"] },
  { key: "title-loc-args", hint: "String array JSON", type: "json", placeholder: "[\"Alice\", \"Bob\"]", info: ALERT_INFO["title-loc-args"] },
  { key: "subtitle-loc-key", hint: "String；本地化 subtitle key", type: "text", info: ALERT_INFO["subtitle-loc-key"] },
  { key: "subtitle-loc-args", hint: "String array JSON", type: "json", placeholder: "[\"Alice\"]", info: ALERT_INFO["subtitle-loc-args"] },
  { key: "loc-key", hint: "String；本地化 body key", type: "text", info: ALERT_INFO["loc-key"] },
  { key: "loc-args", hint: "String array JSON", type: "json", placeholder: "[\"Alice\", \"Bob\"]", info: ALERT_INFO["loc-args"] },
];

const CRITICAL_SOUND_DEFINITIONS = [
  { key: "critical", hint: "Number 1；需 Apple critical alert entitlement", type: "flag", info: CRITICAL_SOUND_INFO.critical },
  { key: "name", hint: "String；default 或 App 內音檔", type: "text", placeholder: "default", info: CRITICAL_SOUND_INFO.name },
  { key: "volume", hint: "Number；0 到 1", type: "number", step: "0.1", info: CRITICAL_SOUND_INFO.volume },
];

if (!config || Object.values(config).some((value) => typeof value !== "string" || value.startsWith("PASTE_"))) {
  setupNotice.hidden = false;
  setupNotice.textContent = "尚未設定 Firebase Web App。請將 console-config.example.js 複製為 console-config.js，填入 Firebase Console 提供的 Web SDK 設定後再部署。";
} else {
  boot(config);
}

function boot(firebaseConfig) {
  const app = initializeApp(firebaseConfig);
  const auth = getAuth(app);
  const form = document.querySelector("#push-form");
  const signInButton = document.querySelector("#sign-in");
  const signOutButton = document.querySelector("#sign-out");
  const accountName = document.querySelector("#account-name");
  const sendButton = document.querySelector("#send");
  const sendStatus = document.querySelector("#send-status");
  const result = document.querySelector("#result");
  const deviceList = document.querySelector("#device-list");
  const deviceStatus = document.querySelector("#device-status");
  const successfulFormatList = document.querySelector("#successful-format-list");
  const successfulFormatStatus = document.querySelector("#successful-format-status");
  const fcmResponsePreview = document.querySelector("#fcm-response-preview");
  let successfulFormats = [];

  renderOptions("#headers-options", HEADER_DEFINITIONS, "header");
  renderOptions("#aps-options", APS_DEFINITIONS, "aps");
  renderOptions("#alert-dictionary-options", ALERT_DEFINITIONS, "alert");
  renderOptions("#critical-sound-options", CRITICAL_SOUND_DEFINITIONS, "critical-sound");
  renderOptions("#android-config-options", ANDROID_CONFIG_DEFINITIONS, "android-config");
  renderOptions("#android-notification-options", ANDROID_NOTIFICATION_DEFINITIONS, "android-notification");
  renderOptions("#android-light-settings-options", LIGHT_SETTINGS_DEFINITIONS, "android-light-settings");
  renderOptions("#android-fcm-options", ANDROID_FCM_OPTIONS_DEFINITIONS, "android-fcm-options");
  setupConditionalPanels();
  setupInfoDialog();

  signInButton.addEventListener("click", async () => {
    try {
      await signInWithPopup(auth, new GoogleAuthProvider());
    } catch (error) {
      showResult(result, "error", `登入失敗：${friendlyError(error)}`);
    }
  });
  signOutButton.addEventListener("click", () => signOut(auth));
  onAuthStateChanged(auth, (user) => {
    const signedIn = Boolean(user);
    form.hidden = !signedIn;
    signInButton.hidden = signedIn;
    signOutButton.hidden = !signedIn;
    accountName.textContent = user?.email ?? "尚未登入";
    result.hidden = true;
    if (signedIn) {
      updatePreview();
      successfulFormatList.textContent = "正在從 Firebase 讀取成功發送格式…";
      successfulFormatStatus.textContent = "正在同步此 Firebase 帳號的成功發送格式…";
      loadSuccessfulFormats(auth).then(async (formats) => {
        if (auth.currentUser?.uid !== user.uid) return;
        if (!formats.length) formats = await migrateLegacySuccessfulFormats(auth);
        if (auth.currentUser?.uid !== user.uid) return;
        successfulFormats = formats;
        renderSuccessfulFormats(successfulFormatList, successfulFormats);
        successfulFormatStatus.textContent = "已同步 Firebase 最近 3 筆成功格式；不包含裝置選取或 FCM token。";
      }).catch((error) => {
        if (auth.currentUser?.uid !== user.uid) return;
        successfulFormatList.textContent = "無法讀取成功發送格式。";
        successfulFormatStatus.textContent = `同步失敗：${friendlyError(error)}`;
      });
      loadDevices(auth, deviceList, deviceStatus, result);
    } else {
      successfulFormats = [];
      successfulFormatList.textContent = "登入後讀取 Firebase 成功發送格式。";
      successfulFormatStatus.textContent = "成功格式會以 Firebase 登入帳號為範圍同步，不包含裝置選取或 FCM token。";
      deviceList.textContent = "登入後讀取 Firebase 裝置清單。";
      deviceStatus.textContent = "App 會將最新 FCM token 註冊到 Firebase Realtime Database；此網頁不會取得 token。";
    }
  });

  document.querySelector("#refresh-devices").addEventListener("click", () => {
    loadDevices(auth, deviceList, deviceStatus, result);
  });
  deviceList.addEventListener("change", updatePreview);

  document.querySelector("#load-custom-example").addEventListener("click", () => {
    document.querySelector("#custom-push-body").value = JSON.stringify({
      pushData: JSON.stringify({ tid: "123456787" }),
      pushType: "creditcard",
      androidPush: {
        androidTitle: "",
        androidBody: "",
      },
    }, null, 2);
    syncPushPresentation();
    updatePreview();
  });

  document.querySelector("#push-title").addEventListener("input", syncPushPresentation);
  document.querySelector("#push-content").addEventListener("input", syncPushPresentation);
  form.addEventListener("input", updatePreview);
  form.addEventListener("change", updatePreview);
  form.addEventListener("submit", async (event) => {
    event.preventDefault();
    result.hidden = true;
    let payload;
    try {
      payload = readForm();
    } catch (error) {
      showResult(result, "error", error.message);
      return;
    }
    const successfulFormat = createSuccessfulFormat(payload);
    sendButton.disabled = true;
    sendStatus.textContent = "正在送往 FCM…";
    fcmResponsePreview.textContent = "正在等待 FCM HTTP v1 Response…";
    try {
      const data = await sendTestPush(auth, payload);
      fcmResponsePreview.textContent = JSON.stringify(data, null, 2);
      if (data.successCount > 0 && data.failureCount === 0) {
        try {
          successfulFormats = await saveSuccessfulFormat(auth, successfulFormat);
          renderSuccessfulFormats(successfulFormatList, successfulFormats);
          successfulFormatStatus.textContent = "已同步 Firebase 最近 3 筆成功格式；不包含裝置選取或 FCM token。";
        } catch (error) {
          successfulFormatStatus.textContent = `推播已成功，但格式同步失敗：${friendlyError(error)}`;
        }
      }
      const lines = [
        `已送出：${data.successCount} 成功、${data.failureCount} 失敗`,
        ...data.responses.map((item) => item.success
          ? `✓ ${item.deviceName}  ${item.messageId}`
          : `× ${item.deviceName}  ${item.error?.code}: ${item.error?.message}`),
      ];
      showResult(result, data.failureCount ? "error" : "success", lines.join("\n"));
    } catch (error) {
      fcmResponsePreview.textContent = `尚未收到 FCM Response：${friendlyError(error)}`;
      showResult(result, "error", `發送失敗：${friendlyError(error)}`);
    } finally {
      sendButton.disabled = false;
      sendStatus.textContent = "";
    }
  });
}

function createSuccessfulFormat(payload) {
  const pushTitle = document.querySelector("#push-title").value;
  const pushContent = document.querySelector("#push-content").value;
  return {
    id: String(Date.now()) + "-" + Math.random().toString(36).slice(2, 8),
    createdAt: Date.now(),
    pushTitle,
    pushContent,
    hasMappedPushPresentation: Boolean(pushTitle || pushContent),
    customPushBodyEditor: document.querySelector("#custom-push-body").value,
    apns: payload.apns ?? null,
    android: payload.android ?? null,
  };
}

async function loadSuccessfulFormats(auth) {
  const user = auth.currentUser;
  if (!user) throw new Error("登入狀態已失效，請重新登入。");
  const response = await fetch(successfulFormatsEndpoint, {
    headers: { Authorization: `Bearer ${await user.getIdToken()}` },
  });
  const data = await response.json().catch(() => ({}));
  if (!response.ok) throw new Error(data.error ?? `伺服器回傳 HTTP ${response.status}`);
  return Array.isArray(data.formats) ? data.formats.filter((item) => isJsonObject(item)) : [];
}

async function saveSuccessfulFormat(auth, format) {
  const user = auth.currentUser;
  if (!user) throw new Error("登入狀態已失效，請重新登入。");
  const response = await fetch(successfulFormatsEndpoint, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${await user.getIdToken()}`,
    },
    body: JSON.stringify(format),
  });
  const data = await response.json().catch(() => ({}));
  if (!response.ok) throw new Error(data.error ?? `伺服器回傳 HTTP ${response.status}`);
  return Array.isArray(data.formats) ? data.formats.filter((item) => isJsonObject(item)) : [];
}

async function migrateLegacySuccessfulFormats(auth) {
  const legacyFormats = readLegacySuccessfulFormats();
  if (!legacyFormats.length) return [];

  let formats = [];
  for (const format of legacyFormats) {
    formats = await saveSuccessfulFormat(auth, format);
  }
  try {
    localStorage.removeItem(LEGACY_SUCCESSFUL_FORMATS_STORAGE_KEY);
  } catch {
    // Migration already succeeded; keeping a redundant local copy is harmless.
  }
  return formats;
}

function readLegacySuccessfulFormats() {
  try {
    const value = JSON.parse(localStorage.getItem(LEGACY_SUCCESSFUL_FORMATS_STORAGE_KEY) ?? "[]");
    return Array.isArray(value) ? value.filter((item) => isJsonObject(item)).slice(-3) : [];
  } catch {
    return [];
  }
}

function renderSuccessfulFormats(container, formats) {
  container.replaceChildren();
  if (!formats.length) {
    container.textContent = "尚無成功發送格式。";
    return;
  }
  formats.forEach((format) => {
    const button = document.createElement("button");
    button.type = "button";
    button.className = "saved-format";
    const copy = document.createElement("span");
    const title = document.createElement("strong");
    title.textContent = successfulFormatLabel(format);
    const detail = document.createElement("small");
    detail.textContent = formatSuccessfulTime(format.createdAt);
    const action = document.createElement("span");
    action.textContent = "載入";
    copy.append(title, detail);
    button.append(copy, action);
    button.addEventListener("click", () => loadSuccessfulFormat(format));
    container.append(button);
  });
}

function successfulFormatLabel(format) {
  if (typeof format.pushTitle === "string" && format.pushTitle.trim()) return format.pushTitle;
  if (typeof format.pushContent === "string" && format.pushContent.trim()) return format.pushContent;
  return "未命名成功格式";
}

function formatSuccessfulTime(value) {
  const timestamp = Number(value);
  if (!Number.isFinite(timestamp)) return "時間未知";
  return new Intl.DateTimeFormat("zh-TW", { dateStyle: "short", timeStyle: "short" }).format(new Date(timestamp));
}

function loadSuccessfulFormat(format) {
  document.querySelector("#custom-push-body").value = typeof format.customPushBodyEditor === "string"
    ? format.customPushBodyEditor
    : "{}";
  document.querySelector("#push-title").value = typeof format.pushTitle === "string" ? format.pushTitle : "";
  document.querySelector("#push-content").value = typeof format.pushContent === "string" ? format.pushContent : "";
  applyApnsConfig(format.apns);
  applyAndroidConfig(format.android);
  if (format.hasMappedPushPresentation) syncPushPresentation();
  updatePreview();
}

function applyApnsConfig(apns) {
  const config = isJsonObject(apns) ? apns : {};
  const headers = isJsonObject(config.headers) ? config.headers : {};
  const aps = isJsonObject(config.payload) && isJsonObject(config.payload.aps) ? config.payload.aps : {};
  applyOptionValues(HEADER_DEFINITIONS, "header", headers);
  applyOptionValues(APS_DEFINITIONS, "aps", aps);

  const hasAlert = Object.hasOwn(aps, "alert");
  setTogglePanelState("#aps-alert-enabled", "#alert-options", hasAlert);
  if (hasAlert) {
    if (typeof aps.alert === "string") {
      document.querySelector("#alert-mode").value = "string";
      document.querySelector("#alert-string").value = aps.alert;
      document.querySelector("#alert-string-field").hidden = false;
      document.querySelector("#alert-dictionary-options").hidden = true;
      applyOptionValues(ALERT_DEFINITIONS, "alert", {});
    } else {
      document.querySelector("#alert-mode").value = "dictionary";
      document.querySelector("#alert-string-field").hidden = true;
      document.querySelector("#alert-dictionary-options").hidden = false;
      applyOptionValues(ALERT_DEFINITIONS, "alert", isJsonObject(aps.alert) ? aps.alert : {});
    }
  } else {
    applyOptionValues(ALERT_DEFINITIONS, "alert", {});
  }

  const hasSound = Object.hasOwn(aps, "sound");
  setTogglePanelState("#aps-sound-enabled", "#sound-options", hasSound);
  if (hasSound) {
    if (typeof aps.sound === "string") {
      document.querySelector("#sound-mode").value = "string";
      document.querySelector("#sound-string").value = aps.sound;
      document.querySelector("#sound-string-field").hidden = false;
      document.querySelector("#critical-sound-options").hidden = true;
      applyOptionValues(CRITICAL_SOUND_DEFINITIONS, "critical-sound", {});
    } else {
      document.querySelector("#sound-mode").value = "critical";
      document.querySelector("#sound-string-field").hidden = true;
      document.querySelector("#critical-sound-options").hidden = false;
      applyOptionValues(CRITICAL_SOUND_DEFINITIONS, "critical-sound", isJsonObject(aps.sound) ? aps.sound : {});
    }
  } else {
    applyOptionValues(CRITICAL_SOUND_DEFINITIONS, "critical-sound", {});
  }
}

function applyAndroidConfig(android) {
  const config = isJsonObject(android) ? android : {};
  const enabled = Object.keys(config).length > 0;
  setTogglePanelState("#android-enabled", "#android-options", enabled);
  applyOptionValues(ANDROID_CONFIG_DEFINITIONS, "android-config", config);

  const notification = isJsonObject(config.notification) ? config.notification : {};
  setTogglePanelState("#android-notification-enabled", "#android-notification-panel", Object.keys(notification).length > 0);
  applyOptionValues(ANDROID_NOTIFICATION_DEFINITIONS, "android-notification", notification);

  const lightSettings = isJsonObject(notification.lightSettings) ? notification.lightSettings : {};
  setTogglePanelState("#android-light-settings-enabled", "#android-light-settings-panel", Object.keys(lightSettings).length > 0);
  applyOptionValues(LIGHT_SETTINGS_DEFINITIONS, "android-light-settings", lightSettings);

  const fcmOptions = isJsonObject(config.fcmOptions) ? config.fcmOptions : {};
  setTogglePanelState("#android-fcm-options-enabled", "#android-fcm-options-panel", Object.keys(fcmOptions).length > 0);
  applyOptionValues(ANDROID_FCM_OPTIONS_DEFINITIONS, "android-fcm-options", fcmOptions);
}

function setTogglePanelState(toggleSelector, panelSelector, enabled) {
  document.querySelector(toggleSelector).checked = enabled;
  document.querySelector(panelSelector).hidden = !enabled;
}

function applyOptionValues(definitions, scope, values) {
  const source = isJsonObject(values) ? values : {};
  definitions.forEach((definition) => {
    const id = optionId(scope, definition.key);
    const enabled = document.querySelector("#" + CSS.escape(id) + "-enabled");
    const included = Object.hasOwn(source, definition.key);
    enabled.checked = included;
    if (definition.type === "flag") return;
    if (definition.type === "expiration") {
      if (included) {
        document.querySelector("#" + CSS.escape(id) + "-value").value = "custom-epoch";
        document.querySelector("#" + CSS.escape(id) + "-custom").value = String(source[definition.key]);
      }
      syncExpirationControl(id, included);
      return;
    }
    const control = document.querySelector("#" + CSS.escape(id) + "-value");
    control.disabled = !included;
    if (!included) {
      control.value = "";
      return;
    }
    if (definition.type === "json") {
      control.value = JSON.stringify(source[definition.key], null, 2);
    } else if (definition.type === "datetime") {
      control.value = formatDateTimeLocal(source[definition.key]);
    } else {
      control.value = String(source[definition.key]);
    }
  });
}

function formatDateTimeLocal(value) {
  const date = new Date(value);
  if (!Number.isFinite(date.getTime())) return "";
  date.setMinutes(date.getMinutes() - date.getTimezoneOffset());
  return date.toISOString().slice(0, 16);
}

async function loadDevices(auth, deviceList, deviceStatus, result) {
  const user = auth.currentUser;
  if (!user) return;
  deviceList.textContent = "正在從 Firebase 讀取已註冊裝置…";
  deviceStatus.textContent = "";
  try {
    const response = await fetch("/api/devices", {
      headers: { Authorization: `Bearer ${await user.getIdToken()}` },
    });
    const data = await response.json().catch(() => ({}));
    if (!response.ok) throw new Error(data.error ?? `伺服器回傳 HTTP ${response.status}`);
    renderDevices(deviceList, data.devices);
    deviceStatus.textContent = data.devices.length
      ? `找到 ${data.devices.length} 台已註冊 iOS 裝置。勾選後以 FCM registration token 直接發送。`
      : "尚未有裝置註冊。請先開啟安裝新版 NotificationTest 的實體 iPhone。";
    updatePreview();
  } catch (error) {
    deviceList.textContent = "無法讀取裝置清單。";
    deviceStatus.textContent = friendlyError(error);
    showResult(result, "error", `讀取裝置失敗：${friendlyError(error)}`);
  }
}

function renderDevices(container, devices) {
  container.replaceChildren();
  if (!devices.length) {
    container.textContent = "尚未有已註冊裝置。";
    return;
  }
  devices.forEach((device) => {
    const label = document.createElement("label");
    label.className = "device-option";
    const checkbox = document.createElement("input");
    checkbox.type = "checkbox";
    checkbox.name = "device-id";
    checkbox.value = device.id;
    const copy = document.createElement("span");
    const title = document.createElement("strong");
    title.textContent = device.deviceName;
    const detail = document.createElement("small");
    detail.textContent = `${device.model} · v${device.appVersion} · ${formatLastSeen(device.updatedAt)}`;
    copy.append(title, detail);
    label.append(checkbox, copy);
    container.append(label);
  });
}

function formatLastSeen(timestamp) {
  if (!Number.isFinite(timestamp) || timestamp <= 0) return "剛註冊";
  return new Intl.DateTimeFormat("zh-TW", { dateStyle: "short", timeStyle: "short" }).format(new Date(timestamp));
}

async function sendTestPush(auth, payload) {
  const user = auth.currentUser;
  if (!user) throw new Error("登入狀態已失效，請重新登入。");

  const response = await fetch(apiEndpoint, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${await user.getIdToken()}`,
    },
    body: JSON.stringify(payload),
  });
  const data = await response.json().catch(() => ({}));
  if (!response.ok) throw new Error(data.error ?? `伺服器回傳 HTTP ${response.status}`);
  return data;
}

function renderOptions(containerSelector, definitions, scope) {
  const container = document.querySelector(containerSelector);
  container.innerHTML = definitions.map((definition) => {
    const id = optionId(scope, definition.key);
    const control = controlMarkup(definition, id);
    return `<div class="option-row"><div class="option-title"><label class="option-toggle" for="${id}-enabled"><input id="${id}-enabled" type="checkbox"><span><code>${definition.key}</code><small>${definition.hint}</small></span></label>${definition.info ? infoButtonMarkup(id, definition.key) : ""}</div>${control}</div>`;
  }).join("");
  definitions.forEach((definition) => {
    const id = optionId(scope, definition.key);
    const enabled = document.querySelector(`#${CSS.escape(id)}-enabled`);
    if (definition.info) bindInfoButton(`#${CSS.escape(id)}-info`, definition.key, definition.info);
    enabled.addEventListener("change", () => {
      if (definition.type === "expiration") {
        syncExpirationControl(id, enabled.checked);
        return;
      }
      const control = document.querySelector(`#${CSS.escape(id)}-value`);
      if (control) control.disabled = !enabled.checked;
    });
    if (definition.type === "expiration") {
      const preset = document.querySelector(`#${CSS.escape(id)}-value`);
      const custom = document.querySelector(`#${CSS.escape(id)}-custom`);
      const dateTime = document.querySelector(`#${CSS.escape(id)}-datetime`);
      preset.addEventListener("change", () => syncExpirationControl(id, enabled.checked));
      custom.addEventListener("input", () => syncExpirationControl(id, enabled.checked));
      dateTime.addEventListener("input", () => syncExpirationControl(id, enabled.checked));
      syncExpirationControl(id, false);
    }
  });
}

function infoButtonMarkup(id, key) {
  const label = escapeAttribute(`${key} 的官方欄位說明`);
  return `<button id="${id}-info" type="button" class="info-button" aria-label="${label}" title="${label}">i</button>`;
}

function setupInfoDialog() {
  const dialog = document.querySelector("#parameter-info-dialog");
  document.querySelector("#parameter-info-close").addEventListener("click", () => dialog.close());
  dialog.addEventListener("click", (event) => {
    if (event.target === dialog) dialog.close();
  });
  bindInfoButton("#aps-alert-info", "alert", APS_INFO.alert);
  bindInfoButton("#aps-sound-info", "sound", APS_INFO.sound);
  bindInfoButton("#android-config-info", "AndroidConfig", ANDROID_CONFIG_INFO);
  bindInfoButton("#android-notification-info", "AndroidNotification", info("Android-specific notification options that can be included in AndroidConfig.", "可包含在 AndroidConfig 中的 Android 專屬通知選項。", FIREBASE_ANDROID_NOTIFICATION_DOC));
  bindInfoButton("#android-light-settings-info", "LightSettings", info("Settings that control notification LED color and blink rate.", "控制通知 LED 顏色與閃爍頻率的設定。", FIREBASE_LIGHT_SETTINGS_DOC));
  bindInfoButton("#android-fcm-options-info", "AndroidFcmOptions", info("Options for features provided by the FCM SDK for Android.", "FCM SDK 為 Android 提供功能所用的選項。", FIREBASE_ANDROID_FCM_OPTIONS_DOC));
  bindInfoButton("#custom-push-body-info", "CustomPushBody", CUSTOM_PUSH_BODY_INFO);
}

function bindInfoButton(selector, key, documentation) {
  const button = document.querySelector(selector);
  if (button) button.addEventListener("click", () => openParameterInfo(key, documentation));
}

function openParameterInfo(key, documentation) {
  const dialog = document.querySelector("#parameter-info-dialog");
  document.querySelector("#parameter-info-title").textContent = key;
  document.querySelector("#parameter-info-english").textContent = documentation.english;
  document.querySelector("#parameter-info-chinese").textContent = documentation.chinese;
  const source = document.querySelector("#parameter-info-source");
  source.href = documentation.source;
  if (!dialog.open) dialog.showModal();
}

function controlMarkup(definition, id) {
  if (definition.type === "flag") return `<span class="flag-value">勾選即送出 <code>1</code></span>`;
  if (definition.type === "boolean") {
    return `<select id="${id}-value" disabled aria-label="${escapeAttribute(definition.key)} boolean value"><option value="true">true</option><option value="false">false</option></select>`;
  }
  if (definition.type === "expiration") {
    return `<div class="expiration-control">
      <select id="${id}-value" aria-label="apns-expiration 保留時間">
        <option value="0">不保存：裝置離線即捨棄</option>
        <option value="3600">現在起 1 小時</option>
        <option value="86400">現在起 1 天</option>
        <option value="604800">現在起 7 天</option>
        <option value="2592000">現在起 30 天</option>
        <option value="custom-date">指定日期／時間（自動換算）</option>
        <option value="custom-epoch">手動輸入 Unix epoch 秒</option>
      </select>
      <input id="${id}-datetime" type="datetime-local" aria-label="自訂 apns-expiration 日期與時間" hidden>
      <input id="${id}-custom" type="number" min="0" step="1" inputmode="numeric" aria-label="自訂 apns-expiration Unix epoch 秒" placeholder="例如 1767225600" hidden>
      <small id="${id}-preview" class="expiration-preview" aria-live="polite"></small>
    </div>`;
  }
  if (definition.type === "select") {
    return `<select id="${id}-value" disabled>${definition.options.map((option) => `<option value="${option}">${option}</option>`).join("")}</select>`;
  }
  if (definition.type === "json") {
    return `<textarea id="${id}-value" disabled rows="3" spellcheck="false" placeholder="${escapeAttribute(definition.placeholder ?? "{}")}"></textarea>`;
  }
  return `<input id="${id}-value" disabled type="${definition.type}" ${definition.min ? `min="${definition.min}"` : ""} ${definition.max ? `max="${definition.max}"` : ""} ${definition.step ? `step="${definition.step}"` : ""} placeholder="${escapeAttribute(definition.placeholder ?? "設定 value")}">`;
}

function setupConditionalPanels() {
  togglePanel("#aps-alert-enabled", "#alert-options");
  togglePanel("#aps-sound-enabled", "#sound-options");
  togglePanel("#android-enabled", "#android-options");
  togglePanel("#android-notification-enabled", "#android-notification-panel");
  togglePanel("#android-light-settings-enabled", "#android-light-settings-panel");
  togglePanel("#android-fcm-options-enabled", "#android-fcm-options-panel");
  document.querySelector("#alert-mode").addEventListener("change", (event) => {
    document.querySelector("#alert-string-field").hidden = event.target.value !== "string";
    document.querySelector("#alert-dictionary-options").hidden = event.target.value !== "dictionary";
  });
  document.querySelector("#sound-mode").addEventListener("change", (event) => {
    document.querySelector("#sound-string-field").hidden = event.target.value !== "string";
    document.querySelector("#critical-sound-options").hidden = event.target.value !== "critical";
  });
}

function togglePanel(toggleSelector, panelSelector) {
  const toggle = document.querySelector(toggleSelector);
  const panel = document.querySelector(panelSelector);
  toggle.addEventListener("change", () => { panel.hidden = !toggle.checked; });
}

function readForm() {
  const customPushBody = serializeCustomPushBody(parseObject("#custom-push-body", "CustomPushBody"));
  document.querySelector("#custom-size").textContent = `${new Blob([JSON.stringify(customPushBody)]).size} bytes`;
  const headers = collectOptions(HEADER_DEFINITIONS, "header");
  const aps = collectOptions(APS_DEFINITIONS, "aps");
  if (document.querySelector("#aps-alert-enabled").checked) aps.alert = readAlert();
  if (document.querySelector("#aps-sound-enabled").checked) aps.sound = readSound();
  const apns = Object.keys(headers).length || Object.keys(aps).length ? { headers, payload: { aps } } : undefined;
  const android = document.querySelector("#android-enabled").checked ? readAndroidConfig() : undefined;

  return {
    deviceIds: [...document.querySelectorAll('input[name="device-id"]:checked')].map((input) => input.value),
    customPushBody,
    ...(apns ? { apns } : {}),
    ...(android ? { android } : {}),
  };
}

function syncPushPresentation() {
  const title = document.querySelector("#push-title").value;
  const content = document.querySelector("#push-content").value;
  const hasContent = Boolean(title || content);
  const alertToggle = document.querySelector("#aps-alert-enabled");
  const alertPanel = document.querySelector("#alert-options");

  if (hasContent) {
    alertToggle.checked = true;
    alertPanel.hidden = false;
    document.querySelector("#alert-mode").value = "dictionary";
    document.querySelector("#alert-string-field").hidden = true;
    document.querySelector("#alert-dictionary-options").hidden = false;
  }
  syncMappedAlertValue("title", title);
  syncMappedAlertValue("body", content);

  if (!hasContent && !hasEnabledAlertFields()) {
    alertToggle.checked = false;
    alertPanel.hidden = true;
  }

  const androidSynced = syncAndroidPushData(title, content);
  document.querySelector("#push-mapping-status").textContent = androidSynced
    ? "已同步 iOS aps.alert 與 androidPush；送出預覽會顯示實際 FCM data 字串。"
    : "已同步 iOS aps.alert；CustomPushBody 目前不是有效 JSON，修正後才可同步 androidPush。";
}

function syncMappedAlertValue(key, value) {
  const id = optionId("alert", key);
  const enabled = document.querySelector(`#${CSS.escape(id)}-enabled`);
  const control = document.querySelector(`#${CSS.escape(id)}-value`);
  const shouldInclude = Boolean(value);
  enabled.checked = shouldInclude;
  control.disabled = !shouldInclude;
  control.value = value;
}

function hasEnabledAlertFields() {
  return ALERT_DEFINITIONS.some((definition) => {
    const id = optionId("alert", definition.key);
    return document.querySelector(`#${CSS.escape(id)}-enabled`).checked;
  });
}

function syncAndroidPushData(title, content) {
  const input = document.querySelector("#custom-push-body");
  let customPushBody;
  try {
    customPushBody = JSON.parse(input.value || "{}");
  } catch {
    return false;
  }
  if (!isJsonObject(customPushBody)) return false;

  let androidPush = customPushBody.androidPush;
  if (typeof androidPush === "string") {
    try {
      androidPush = JSON.parse(androidPush);
    } catch {
      androidPush = {};
    }
  }
  if (!isJsonObject(androidPush)) androidPush = {};
  customPushBody.androidPush = {
    ...androidPush,
    androidTitle: title,
    androidBody: content,
  };
  input.value = JSON.stringify(customPushBody, null, 2);
  return true;
}

function isJsonObject(value) {
  return value !== null && typeof value === "object" && !Array.isArray(value);
}

function serializeCustomPushBody(value) {
  const result = {};
  for (const [key, item] of Object.entries(value)) {
    if (item === null || !["string", "number", "boolean", "object"].includes(typeof item)) {
      throw new Error(`CustomPushBody.${key} 必須是字串、數字、布林值、object 或 array。`);
    }
    result[key] = typeof item === "object" ? JSON.stringify(item) : String(item);
  }
  return result;
}

function readAndroidConfig() {
  const android = collectOptions(ANDROID_CONFIG_DEFINITIONS, "android-config");
  if (document.querySelector("#android-notification-enabled").checked) {
    const notification = collectOptions(ANDROID_NOTIFICATION_DEFINITIONS, "android-notification");
    if (document.querySelector("#android-light-settings-enabled").checked) {
      const lightSettings = collectOptions(LIGHT_SETTINGS_DEFINITIONS, "android-light-settings");
      if (!["color", "lightOnDurationMillis", "lightOffDurationMillis"].every((key) => Object.hasOwn(lightSettings, key))) {
        throw new Error("已勾選 lightSettings，請勾選並設定 color、lightOnDurationMillis、lightOffDurationMillis。");
      }
      notification.lightSettings = lightSettings;
    }
    if (!Object.keys(notification).length) throw new Error("已勾選 AndroidNotification，請至少勾選一個固定 key。");
    android.notification = notification;
  }
  if (document.querySelector("#android-fcm-options-enabled").checked) {
    const fcmOptions = collectOptions(ANDROID_FCM_OPTIONS_DEFINITIONS, "android-fcm-options");
    if (!Object.keys(fcmOptions).length) throw new Error("已勾選 AndroidFcmOptions，請至少勾選一個固定 key。");
    android.fcmOptions = fcmOptions;
  }
  if (!Object.keys(android).length) throw new Error("已勾選 AndroidConfig，請至少勾選一個固定 key。");
  return android;
}

function readAlert() {
  if (document.querySelector("#alert-mode").value === "string") {
    const value = document.querySelector("#alert-string").value;
    if (!value) throw new Error("已勾選 alert，但 alert string 尚未填寫。");
    return value;
  }
  const alert = collectOptions(ALERT_DEFINITIONS, "alert");
  if (!Object.keys(alert).length) throw new Error("已勾選 alert dictionary，請至少勾選一個 alert key。");
  return alert;
}

function readSound() {
  if (document.querySelector("#sound-mode").value === "string") {
    const value = document.querySelector("#sound-string").value;
    if (!value) throw new Error("已勾選 sound，但 sound string 尚未填寫。");
    return value;
  }
  const sound = collectOptions(CRITICAL_SOUND_DEFINITIONS, "critical-sound");
  if (!sound.name) throw new Error("critical sound 必須勾選並設定 name；Firebase Admin SDK 需要此欄位。");
  return sound;
}

function collectOptions(definitions, scope) {
  const result = {};
  for (const definition of definitions) {
    const id = optionId(scope, definition.key);
    const enabled = document.querySelector(`#${CSS.escape(id)}-enabled`);
    if (!enabled.checked) continue;
    if (definition.type === "flag") {
      result[definition.key] = 1;
      continue;
    }
    if (definition.type === "expiration") {
      result[definition.key] = readExpiration(id);
      continue;
    }
    const control = document.querySelector(`#${CSS.escape(id)}-value`);
    const value = control.value;
    if (value === "") throw new Error(`已勾選 ${definition.key}，請設定 value。`);
    if (definition.type === "number") {
      const numericValue = Number(value);
      if (!Number.isFinite(numericValue)) throw new Error(`${definition.key} 必須是有效數字。`);
      result[definition.key] = numericValue;
    } else if (definition.type === "json") {
      try {
        const json = JSON.parse(value);
        assertJsonShape(json, definition);
        result[definition.key] = json;
      } catch {
        throw new Error(`${definition.key} 必須是有效 ${definition.jsonShape === "string-object" ? "字串 JSON object" : "JSON"}。`);
      }
    } else if (definition.type === "boolean") {
      result[definition.key] = value === "true";
    } else if (definition.type === "datetime") {
      const timestamp = new Date(value);
      if (!value || !Number.isFinite(timestamp.getTime())) throw new Error(`${definition.key} 請選擇日期與時間。`);
      result[definition.key] = timestamp.toISOString();
    } else {
      result[definition.key] = value;
    }
  }
  return result;
}

function assertJsonShape(value, definition) {
  if (definition.jsonShape === "string-object") {
    if (!value || Array.isArray(value) || typeof value !== "object" || Object.values(value).some((item) => typeof item !== "string")) {
      throw new Error("not string object");
    }
  }
  if (definition.jsonShape === "string-array" && (!Array.isArray(value) || value.some((item) => typeof item !== "string"))) {
    throw new Error("not string array");
  }
  if (definition.jsonShape === "number-array" && (!Array.isArray(value) || value.some((item) => typeof item !== "number" || !Number.isFinite(item)))) {
    throw new Error("not number array");
  }
}

function syncExpirationControl(id, enabled) {
  const preset = document.querySelector(`#${CSS.escape(id)}-value`);
  const custom = document.querySelector(`#${CSS.escape(id)}-custom`);
  const dateTime = document.querySelector(`#${CSS.escape(id)}-datetime`);
  const preview = document.querySelector(`#${CSS.escape(id)}-preview`);
  const dateSelected = preset.value === "custom-date";
  const epochSelected = preset.value === "custom-epoch";
  preset.disabled = !enabled;
  dateTime.hidden = !dateSelected;
  dateTime.disabled = !enabled || !dateSelected;
  custom.hidden = !epochSelected;
  custom.disabled = !enabled || !epochSelected;
  preview.hidden = !enabled;
  if (!enabled) return;
  try {
    const expiration = readExpiration(id);
    preview.textContent = expiration === "0"
      ? "將送出 apns-expiration: 0（裝置離線時不保存）"
      : `將送出 apns-expiration: ${expiration}（${formatUnixSecond(expiration)}）`;
  } catch (error) {
    preview.textContent = error.message;
  }
}

function readExpiration(id) {
  const preset = document.querySelector(`#${CSS.escape(id)}-value`).value;
  if (preset === "custom-date") {
    const value = document.querySelector(`#${CSS.escape(id)}-datetime`).value;
    const milliseconds = new Date(value).getTime();
    if (!value || !Number.isFinite(milliseconds)) throw new Error("請選擇日期與時間。時間會以本機瀏覽器時區換算。");
    return String(Math.floor(milliseconds / 1_000));
  }
  if (preset === "custom-epoch") {
    const value = document.querySelector(`#${CSS.escape(id)}-custom`).value.trim();
    if (!/^\d+$/.test(value)) throw new Error("請填入 0 或正整數的 Unix epoch 秒。");
    return value;
  }
  if (preset === "0") return "0";
  return String(Math.floor(Date.now() / 1_000) + Number(preset));
}

function formatUnixSecond(value) {
  return new Intl.DateTimeFormat("zh-TW", {
    dateStyle: "short",
    timeStyle: "short",
  }).format(new Date(Number(value) * 1_000));
}

function parseObject(selector, name) {
  try {
    const value = JSON.parse(document.querySelector(selector).value || "{}");
    if (!value || Array.isArray(value) || typeof value !== "object") throw new Error();
    return value;
  } catch {
    throw new Error(`${name} 必須是有效 JSON object。`);
  }
}

function updatePreview() {
  try {
    const payload = readForm();
    document.querySelector("#payload-preview").textContent = JSON.stringify(payload, null, 2);
    document.querySelector("#fcm-request-preview").textContent = JSON.stringify(buildFcmRequestPreview(payload), null, 2);
    document.querySelector("#ios-user-info-preview").textContent = JSON.stringify(buildIosUserInfoPreview(payload), null, 2);
  } catch (error) {
    const message = `等待完成欄位：${error.message}`;
    document.querySelector("#payload-preview").textContent = message;
    document.querySelector("#fcm-request-preview").textContent = message;
    document.querySelector("#ios-user-info-preview").textContent = message;
  }
}

function buildFcmRequestPreview(payload) {
  const targetCount = payload.deviceIds.length;
  const tokenPlaceholder = targetCount
    ? `<由後端解析的 FCM registration token；將對 ${targetCount} 台裝置各送一次>`
    : "<請先勾選裝置；實際 token 永不顯示於瀏覽器>";
  const message = {
    token: tokenPlaceholder,
    ...(Object.keys(payload.customPushBody).length ? { data: payload.customPushBody } : {}),
    ...(payload.apns ? { apns: payload.apns } : {}),
    ...(payload.android ? { android: toFcmAndroidConfig(payload.android) } : {}),
  };
  return { message };
}

function buildIosUserInfoPreview(payload) {
  const aps = payload.apns?.payload?.aps;
  return {
    ...(aps && Object.keys(aps).length ? { aps } : {}),
    ...payload.customPushBody,
    "gcm.message_id": "<FCM 動態產生>",
    "google.c.sender.id": "<FCM 動態產生>",
    "google.c.a.e": 1,
    "google.c.fid": "<FCM 動態產生>",
  };
}

function toFcmAndroidConfig(config) {
  const result = {};
  for (const [key, value] of Object.entries(config)) {
    switch (key) {
      case "bandwidthConstrainedOk": result.bandwidth_constrained_ok = value; break;
      case "collapseKey": result.collapse_key = value; break;
      case "data": result.data = value; break;
      case "directBootOk": result.direct_boot_ok = value; break;
      case "fcmOptions": result.fcm_options = toFcmAndroidFcmOptions(value); break;
      case "notification": result.notification = toFcmAndroidNotification(value); break;
      case "priority": result.priority = toFcmAndroidMessagePriority(value); break;
      case "restrictedPackageName": result.restricted_package_name = value; break;
      case "restrictedSatelliteOk": result.restricted_satellite_ok = value; break;
      case "ttl": result.ttl = `${Math.floor(value / 1_000)}s`; break;
    }
  }
  return result;
}

function toFcmAndroidFcmOptions(options) {
  return Object.hasOwn(options, "analyticsLabel") ? { analytics_label: options.analyticsLabel } : {};
}

function toFcmAndroidNotification(notification) {
  const result = {};
  for (const [key, value] of Object.entries(notification)) {
    switch (key) {
      case "body":
      case "icon":
      case "color":
      case "sound":
      case "sticky":
      case "tag":
      case "ticker":
      case "title":
        result[key] = value;
        break;
      case "clickAction": result.click_action = value; break;
      case "bodyLocKey": result.body_loc_key = value; break;
      case "bodyLocArgs": result.body_loc_args = value; break;
      case "titleLocKey": result.title_loc_key = value; break;
      case "titleLocArgs": result.title_loc_args = value; break;
      case "channelId": result.channel_id = value; break;
      case "eventTimestamp": result.event_time = new Date(value).toISOString(); break;
      case "localOnly": result.local_only = value; break;
      case "priority": result.notification_priority = toFcmNotificationPriority(value); break;
      case "defaultSound": result.default_sound = value; break;
      case "defaultVibrateTimings": result.default_vibrate_timings = value; break;
      case "vibrateTimingsMillis": result.vibrate_timings = value.map((milliseconds) => `${milliseconds / 1_000}s`); break;
      case "defaultLightSettings": result.default_light_settings = value; break;
      case "visibility": result.visibility = value.toUpperCase(); break;
      case "notificationCount": result.notification_count = value; break;
      case "lightSettings": result.light_settings = toFcmLightSettings(value); break;
      case "imageUrl": result.image = value; break;
      case "proxy": result.proxy = toFcmProxy(value); break;
    }
  }
  return result;
}

function toFcmLightSettings(settings) {
  const color = settings.color.replace("#", "");
  const result = {
    color: {
      red: parseInt(color.slice(0, 2), 16) / 255,
      green: parseInt(color.slice(2, 4), 16) / 255,
      blue: parseInt(color.slice(4, 6), 16) / 255,
    },
    light_on_duration: `${settings.lightOnDurationMillis / 1_000}s`,
    light_off_duration: `${settings.lightOffDurationMillis / 1_000}s`,
  };
  if (color.length === 8) result.color.alpha = parseInt(color.slice(6, 8), 16) / 255;
  return result;
}

function toFcmAndroidMessagePriority(value) {
  return value === "high" ? "HIGH" : "NORMAL";
}

function toFcmNotificationPriority(value) {
  return {
    min: "PRIORITY_MIN",
    low: "PRIORITY_LOW",
    default: "PRIORITY_DEFAULT",
    high: "PRIORITY_HIGH",
    max: "PRIORITY_MAX",
  }[value];
}

function toFcmProxy(value) {
  return {
    allow: "ALLOW",
    deny: "DENY",
    if_priority_lowered: "IF_PRIORITY_LOWERED",
  }[value];
}

function optionId(scope, key) {
  return `${scope}-${key}`.replace(/[^a-zA-Z0-9_-]/g, "-");
}

function escapeAttribute(value) {
  return String(value)
    .replaceAll("&", "&amp;")
    .replaceAll('"', "&quot;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;");
}

function showResult(element, kind, message) {
  element.hidden = false;
  element.className = `card result ${kind}`;
  element.textContent = message;
}

function friendlyError(error) {
  return error?.message || error?.code || "發生未知錯誤。";
}
