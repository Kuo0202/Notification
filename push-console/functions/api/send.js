const MAX_DEVICES_PER_SEND = 20;
const MAX_APNS_PAYLOAD_BYTES = 4_096;
const MAX_ANDROID_CONFIG_BYTES = 8_000;
const GOOGLE_SCOPES = [
  "https://www.googleapis.com/auth/firebase.messaging",
  "https://www.googleapis.com/auth/firebase.database",
  "https://www.googleapis.com/auth/userinfo.email",
].join(" ");
const GOOGLE_TOKEN_ENDPOINT = "https://oauth2.googleapis.com/token";
const FIREBASE_JWKS_URL = "https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com";
const APNS_HEADERS = new Set([
  "apns-id",
  "apns-expiration",
  "apns-priority",
  "apns-topic",
  "apns-collapse-id",
  "apns-push-type",
]);
const APNS_PUSH_TYPES = new Set([
  "alert", "background", "complication", "controls", "fileprovider",
  "liveactivity", "location", "mdm", "pushtotalk", "voip", "widgets",
]);
const APS_KEYS = new Set([
  "alert", "badge", "sound", "thread-id", "category", "content-available",
  "mutable-content", "target-content-id", "interruption-level", "relevance-score",
  "filter-criteria", "stale-date", "content-state", "timestamp", "event",
  "dismissal-date", "attributes-type", "attributes",
]);
const ALERT_KEYS = new Set([
  "title", "subtitle", "body", "launch-image", "title-loc-key", "title-loc-args",
  "subtitle-loc-key", "subtitle-loc-args", "loc-key", "loc-args",
]);
const RESERVED_DATA_KEYS = new Set(["from", "message_type", "collapse_key"]);
const MAX_ANDROID_TTL_MILLIS = 2_419_200_000;
const ANDROID_NOTIFICATION_KEYS = new Set([
  "body", "bodyLocArgs", "bodyLocKey", "channelId", "clickAction", "color",
  "defaultLightSettings", "defaultSound", "defaultVibrateTimings", "eventTimestamp",
  "icon", "imageUrl", "lightSettings", "localOnly", "notificationCount", "priority",
  "proxy", "sound", "sticky", "tag", "ticker", "title", "titleLocArgs",
  "titleLocKey", "vibrateTimingsMillis", "visibility",
]);

let serviceAccessToken = null;
let firebasePublicKeys = { expiresAt: 0, keys: new Map() };

export async function onRequestPost(context) {
  try {
    rejectCrossOriginRequest(context.request);
    const operator = await verifyConsoleOperator(context.request, context.env);
    const input = validateRequest(await readJsonBody(context.request));
    const accessToken = await getGoogleAccessToken(context.env);
    const registrations = await fetchDeviceRegistrations(context.env, accessToken);
    const targets = selectTargetRegistrations(input.deviceIds, registrations);
    const responses = await mapWithConcurrency(targets, 4, (target, index) => (
      sendTokenMessage(target, index, input, accessToken, context.env.FIREBASE_PROJECT_ID)
    ));
    const successCount = responses.filter((response) => response.success).length;

    console.log("Private test push attempted", JSON.stringify({
      uid: operator.uid,
      recipientCount: targets.length,
      successCount,
      failureCount: targets.length - successCount,
      hasApnsConfig: Boolean(input.apns),
      hasAndroidConfig: Boolean(input.android),
      customPushBodyKeys: Object.keys(input.customPushBody).length,
    }));

    return json({
      successCount,
      failureCount: targets.length - successCount,
      responses,
    });
  } catch (error) {
    if (error instanceof ApiError) return json({ error: error.message }, error.status);
    console.error("Unexpected push console failure", error instanceof Error ? error.message : String(error));
    return json({ error: "發送服務暫時無法使用，請稍後再試。" }, 500);
  }
}

export function onRequestOptions() {
  return new Response(null, { status: 204, headers: noStoreHeaders() });
}

export class ApiError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

export function rejectCrossOriginRequest(request) {
  const origin = request.headers.get("Origin");
  if (origin && origin !== new URL(request.url).origin) {
    throw new ApiError(403, "不接受跨網域的發送請求。");
  }
}

async function readJsonBody(request) {
  const contentLength = Number(request.headers.get("Content-Length") ?? 0);
  if (contentLength > 64_000) throw new ApiError(413, "推播設定過大。");
  try {
    return await request.json();
  } catch {
    throw new ApiError(400, "推播內容必須是 JSON。");
  }
}

export async function verifyConsoleOperator(request, env) {
  const projectId = requiredEnvironment(env, "FIREBASE_PROJECT_ID");
  const allowedEmail = requiredEnvironment(env, "PUSH_CONSOLE_ALLOWED_EMAIL").toLowerCase();
  const token = request.headers.get("Authorization")?.match(/^Bearer\s+(.+)$/i)?.[1];
  if (!token) throw new ApiError(401, "請先以被允許的 Google 帳號登入推播後台。");

  const claims = await verifyFirebaseIdToken(token, projectId);
  if (!claims.email_verified || typeof claims.email !== "string") {
    throw new ApiError(403, "此 Firebase 帳號尚未驗證 email。");
  }
  if (claims.email.toLowerCase() !== allowedEmail) {
    throw new ApiError(403, "此帳號沒有發送測試推播的權限。");
  }
  return { uid: claims.sub, email: claims.email };
}

async function verifyFirebaseIdToken(token, projectId) {
  const pieces = token.split(".");
  if (pieces.length !== 3) throw new ApiError(401, "Firebase 登入憑證格式錯誤。");
  const [encodedHeader, encodedPayload, encodedSignature] = pieces;
  const header = decodeJwtSegment(encodedHeader, "header");
  const claims = decodeJwtSegment(encodedPayload, "payload");
  if (header.alg !== "RS256" || typeof header.kid !== "string") {
    throw new ApiError(401, "Firebase 登入憑證演算法錯誤。");
  }

  const now = Math.floor(Date.now() / 1_000);
  if (
    claims.aud !== projectId
    || claims.iss !== `https://securetoken.google.com/${projectId}`
    || typeof claims.sub !== "string" || !claims.sub || claims.sub.length > 128
    || !Number.isFinite(claims.exp) || claims.exp <= now
    || !Number.isFinite(claims.iat) || claims.iat > now
    || !Number.isFinite(claims.auth_time) || claims.auth_time > now
  ) {
    throw new ApiError(401, "Firebase 登入憑證驗證失敗。");
  }

  const jwk = await getFirebasePublicKey(header.kid);
  const key = await crypto.subtle.importKey(
    "jwk",
    jwk,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["verify"],
  );
  const verified = await crypto.subtle.verify(
    { name: "RSASSA-PKCS1-v1_5" },
    key,
    base64UrlToBytes(encodedSignature),
    new TextEncoder().encode(`${encodedHeader}.${encodedPayload}`),
  );
  if (!verified) throw new ApiError(401, "Firebase 登入憑證簽章驗證失敗。");
  return claims;
}

async function getFirebasePublicKey(kid) {
  let key = firebasePublicKeys.keys.get(kid);
  if (!key || firebasePublicKeys.expiresAt <= Date.now()) {
    await refreshFirebasePublicKeys();
    key = firebasePublicKeys.keys.get(kid);
  }
  if (!key) throw new ApiError(401, "Firebase 登入憑證的簽章 key 已失效。");
  return key;
}

async function refreshFirebasePublicKeys() {
  const response = await fetch(FIREBASE_JWKS_URL);
  if (!response.ok) throw new ApiError(503, "暫時無法驗證 Firebase 登入狀態。");
  const body = await response.json();
  const keys = new Map((Array.isArray(body.keys) ? body.keys : [])
    .filter((key) => key?.kty === "RSA" && key.alg === "RS256" && typeof key.kid === "string")
    .map((key) => [key.kid, key]));
  const maxAge = Number(response.headers.get("Cache-Control")?.match(/max-age=(\d+)/)?.[1] ?? 300);
  firebasePublicKeys = { keys, expiresAt: Date.now() + Math.max(60, maxAge) * 1_000 };
}

function validateRequest(data) {
  if (!isPlainObject(data)) throw new ApiError(400, "推播內容格式錯誤。");
  const deviceIds = validateDeviceIDs(data.deviceIds);
  const customPushBody = validateCustomPushBody(data.customPushBody);
  const apns = validateApnsConfig(data.apns);
  const android = validateAndroidConfig(data.android);
  const apnsPayload = { aps: apns?.payload?.aps ?? {}, ...customPushBody };
  if ((apns || Object.keys(customPushBody).length) && bytesOf(apnsPayload) > MAX_APNS_PAYLOAD_BYTES) {
    throw new ApiError(400, `APNs payload 為 ${bytesOf(apnsPayload)} bytes，超過 ${MAX_APNS_PAYLOAD_BYTES} bytes 上限。`);
  }
  return { deviceIds, customPushBody, apns, android };
}

function validateDeviceIDs(value) {
  const deviceIds = [...new Set((Array.isArray(value) ? value : [])
    .filter((id) => typeof id === "string")
    .map((id) => id.trim())
    .filter(Boolean))];
  if (!deviceIds.length) throw new ApiError(400, "請至少選擇一台已註冊裝置。");
  if (deviceIds.length > MAX_DEVICES_PER_SEND) {
    throw new ApiError(400, `每次最多可傳送 ${MAX_DEVICES_PER_SEND} 台裝置。`);
  }
  if (deviceIds.some((id) => !/^[A-Za-z0-9_-]{1,128}$/.test(id))) {
    throw new ApiError(400, "裝置識別碼格式錯誤。");
  }
  return deviceIds;
}

function validateCustomPushBody(value) {
  if (value === undefined || value === null) return {};
  if (!isPlainObject(value)) throw new ApiError(400, "CustomPushBody 必須是 JSON object。");
  const result = {};
  for (const [key, item] of Object.entries(value)) {
    if (!/^[A-Za-z0-9_.-]{1,128}$/.test(key) || key.startsWith("google.") || key.startsWith("gcm.") || RESERVED_DATA_KEYS.has(key)) {
      throw new ApiError(400, `CustomPushBody key「${key}」不是可用的 FCM data key。`);
    }
    if (
      item === null
      || !["string", "number", "boolean", "object"].includes(typeof item)
      || (typeof item === "object" && !Array.isArray(item) && !isPlainObject(item))
    ) {
      throw new ApiError(400, `CustomPushBody.${key} 必須是字串、數字、布林值、object 或 array。`);
    }
    if (typeof item === "object") assertJson(item, `CustomPushBody.${key}`, 0);
    result[key] = typeof item === "object" ? JSON.stringify(item) : String(item);
  }
  return result;
}

function validateApnsConfig(value) {
  if (value === undefined || value === null) return undefined;
  if (!isPlainObject(value)) throw new ApiError(400, "ApnsConfig 格式錯誤。");
  const inputHeaders = value.headers ?? {};
  const inputAps = value.payload?.aps ?? {};
  if (!isPlainObject(inputHeaders) || !isPlainObject(inputAps)) {
    throw new ApiError(400, "ApnsConfig headers 或 payload.aps 格式錯誤。");
  }
  const headers = {};
  for (const [key, item] of Object.entries(inputHeaders)) {
    if (!APNS_HEADERS.has(key)) throw new ApiError(400, `不支援的 APNs header：${key}`);
    headers[key] = validateApnsHeader(key, item);
  }
  const aps = {};
  for (const [key, item] of Object.entries(inputAps)) {
    if (!APS_KEYS.has(key)) throw new ApiError(400, `不支援的 aps key：${key}`);
    aps[key] = validateApsValue(key, item);
  }
  if (!Object.keys(headers).length && !Object.keys(aps).length) return undefined;
  return {
    ...(Object.keys(headers).length ? { headers } : {}),
    ...(Object.keys(aps).length ? { payload: { aps } } : {}),
  };
}

function validateApnsHeader(key, value) {
  const string = requiredString(value, `APNs header ${key}`, 512);
  if (key === "apns-id") {
    if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(string)) {
      throw new ApiError(400, "apns-id 必須是 canonical UUID。");
    }
    return string.toLowerCase();
  }
  if (key === "apns-expiration" && !/^\d+$/.test(string)) {
    throw new ApiError(400, "apns-expiration 必須是 Unix epoch 秒數。");
  }
  if (key === "apns-priority" && !["1", "5", "10"].includes(string)) {
    throw new ApiError(400, "apns-priority 只能是 1、5 或 10。");
  }
  if (key === "apns-collapse-id" && bytesOf(string) > 64) {
    throw new ApiError(400, "apns-collapse-id 不可超過 64 bytes。");
  }
  if (key === "apns-push-type" && !APNS_PUSH_TYPES.has(string)) {
    throw new ApiError(400, "不支援的 apns-push-type。");
  }
  return string;
}

function validateApsValue(key, value) {
  switch (key) {
    case "alert": return validateAlert(value);
    case "badge": return integer(value, "badge", 0, 99_999);
    case "sound": return validateSound(value);
    case "thread-id":
    case "category":
    case "target-content-id":
    case "filter-criteria":
    case "attributes-type":
      return requiredString(value, key, 1_024);
    case "content-available":
    case "mutable-content":
      if (value !== 1) throw new ApiError(400, `${key} 必須是數字 1。`);
      return 1;
    case "interruption-level":
      if (!["passive", "active", "time-sensitive", "critical"].includes(value)) {
        throw new ApiError(400, "interruption-level 格式錯誤。");
      }
      return value;
    case "relevance-score": return finiteNumber(value, "relevance-score");
    case "stale-date":
    case "timestamp":
    case "dismissal-date":
      return integer(value, key, 0, 9_999_999_999);
    case "event":
      if (!["start", "update", "end"].includes(value)) throw new ApiError(400, "event 必須是 start、update 或 end。");
      return value;
    case "content-state":
    case "attributes":
      return jsonObject(value, key);
    default:
      throw new ApiError(400, `未處理的 aps key：${key}`);
  }
}

function validateAlert(value) {
  if (typeof value === "string") return requiredString(value, "alert", 2_000);
  if (!isPlainObject(value)) throw new ApiError(400, "alert 必須是字串或 JSON object。");
  const result = {};
  for (const [key, item] of Object.entries(value)) {
    if (!ALERT_KEYS.has(key)) throw new ApiError(400, `不支援的 alert key：${key}`);
    if (["title-loc-args", "subtitle-loc-args", "loc-args"].includes(key)) {
      if (!Array.isArray(item) || item.some((entry) => typeof entry !== "string")) {
        throw new ApiError(400, `${key} 必須是字串陣列。`);
      }
      result[key] = item;
    } else {
      result[key] = requiredString(item, `alert.${key}`, 2_000);
    }
  }
  if (!Object.keys(result).length) throw new ApiError(400, "alert dictionary 至少要勾選一個欄位。");
  return result;
}

function validateSound(value) {
  if (typeof value === "string") return requiredString(value, "sound", 256);
  if (!isPlainObject(value)) throw new ApiError(400, "sound 必須是字串或 critical sound object。");
  const result = {};
  for (const [key, item] of Object.entries(value)) {
    if (!["critical", "name", "volume"].includes(key)) throw new ApiError(400, `不支援的 critical sound key：${key}`);
    if (key === "critical") {
      if (item !== 1) throw new ApiError(400, "sound.critical 必須是數字 1。");
      result.critical = 1;
    } else if (key === "name") {
      result.name = requiredString(item, "sound.name", 256);
    } else {
      result.volume = finiteNumber(item, "sound.volume", 0, 1);
    }
  }
  if (!result.name) throw new ApiError(400, "critical sound 需要 sound.name。");
  return result;
}

function validateAndroidConfig(value) {
  if (value === undefined || value === null) return undefined;
  const config = jsonObject(value, "AndroidConfig");
  if (bytesOf(config) > MAX_ANDROID_CONFIG_BYTES) throw new ApiError(400, "AndroidConfig 超過 8 KB。");
  const result = {};
  for (const [key, item] of Object.entries(config)) {
    switch (key) {
      case "bandwidthConstrainedOk":
        result.bandwidth_constrained_ok = requiredBoolean(item, "AndroidConfig.bandwidthConstrainedOk");
        break;
      case "collapseKey":
        result.collapse_key = requiredString(item, "AndroidConfig.collapseKey", 256);
        break;
      case "data":
        result.data = validateAndroidData(item);
        break;
      case "directBootOk":
        result.direct_boot_ok = requiredBoolean(item, "AndroidConfig.directBootOk");
        break;
      case "fcmOptions":
        result.fcm_options = validateAndroidFcmOptions(item);
        break;
      case "notification":
        result.notification = validateAndroidNotification(item);
        break;
      case "priority":
        result.priority = androidMessagePriority(item);
        break;
      case "restrictedPackageName":
        result.restricted_package_name = requiredString(item, "AndroidConfig.restrictedPackageName", 256);
        break;
      case "restrictedSatelliteOk":
        result.restricted_satellite_ok = requiredBoolean(item, "AndroidConfig.restrictedSatelliteOk");
        break;
      case "ttl":
        result.ttl = ttlDuration(item);
        break;
      default:
        throw new ApiError(400, "不支援的 AndroidConfig key：" + key);
    }
  }
  if (!Object.keys(result).length) throw new ApiError(400, "AndroidConfig 至少要包含一個欄位。");
  return result;
}

function validateAndroidData(value) {
  if (!isPlainObject(value) || !Object.keys(value).length) {
    throw new ApiError(400, "AndroidConfig.data 必須是至少包含一個欄位的 JSON object。");
  }
  const result = {};
  for (const [key, item] of Object.entries(value)) {
    if (!key || key.length > 128 || typeof item !== "string") {
      throw new ApiError(400, "AndroidConfig.data 的 key 最多 128 字元，且每個 value 都必須是字串。");
    }
    result[key] = item;
  }
  return result;
}

function validateAndroidFcmOptions(value) {
  const options = jsonObject(value, "AndroidFcmOptions");
  const result = {};
  for (const [key, item] of Object.entries(options)) {
    if (key !== "analyticsLabel") throw new ApiError(400, "不支援的 AndroidFcmOptions key：" + key);
    result.analytics_label = requiredString(item, "AndroidFcmOptions.analyticsLabel", 256);
  }
  if (!Object.keys(result).length) throw new ApiError(400, "AndroidFcmOptions 至少要包含 analyticsLabel。");
  return result;
}

function validateAndroidNotification(value) {
  const notification = jsonObject(value, "AndroidNotification");
  const result = {};
  for (const [key, item] of Object.entries(notification)) {
    if (!ANDROID_NOTIFICATION_KEYS.has(key)) throw new ApiError(400, "不支援的 AndroidNotification key：" + key);
    switch (key) {
      case "body":
      case "icon":
      case "color":
      case "sound":
      case "tag":
      case "ticker":
      case "title":
        result[key] = requiredString(item, "AndroidNotification." + key, 4_096);
        break;
      case "clickAction":
        result.click_action = requiredString(item, "AndroidNotification.clickAction", 1_024);
        break;
      case "bodyLocKey":
        result.body_loc_key = requiredString(item, "AndroidNotification.bodyLocKey", 1_024);
        break;
      case "bodyLocArgs":
        result.body_loc_args = stringArray(item, "AndroidNotification.bodyLocArgs");
        break;
      case "titleLocKey":
        result.title_loc_key = requiredString(item, "AndroidNotification.titleLocKey", 1_024);
        break;
      case "titleLocArgs":
        result.title_loc_args = stringArray(item, "AndroidNotification.titleLocArgs");
        break;
      case "channelId":
        result.channel_id = requiredString(item, "AndroidNotification.channelId", 1_024);
        break;
      case "sticky":
        result.sticky = requiredBoolean(item, "AndroidNotification.sticky");
        break;
      case "eventTimestamp":
        result.event_time = timestampString(item, "AndroidNotification.eventTimestamp");
        break;
      case "localOnly":
        result.local_only = requiredBoolean(item, "AndroidNotification.localOnly");
        break;
      case "priority":
        result.notification_priority = notificationPriority(item);
        break;
      case "defaultSound":
        result.default_sound = requiredBoolean(item, "AndroidNotification.defaultSound");
        break;
      case "defaultVibrateTimings":
        result.default_vibrate_timings = requiredBoolean(item, "AndroidNotification.defaultVibrateTimings");
        break;
      case "vibrateTimingsMillis":
        result.vibrate_timings = millisecondDurations(item, "AndroidNotification.vibrateTimingsMillis");
        break;
      case "defaultLightSettings":
        result.default_light_settings = requiredBoolean(item, "AndroidNotification.defaultLightSettings");
        break;
      case "visibility":
        result.visibility = enumValue(item, "AndroidNotification.visibility", {
          private: "PRIVATE",
          public: "PUBLIC",
          secret: "SECRET",
        });
        break;
      case "notificationCount":
        result.notification_count = integer(item, "AndroidNotification.notificationCount", 0, 2_147_483_647);
        break;
      case "lightSettings":
        result.light_settings = validateLightSettings(item);
        break;
      case "imageUrl":
        result.image = requiredString(item, "AndroidNotification.imageUrl", 2_048);
        break;
      case "proxy":
        result.proxy = enumValue(item, "AndroidNotification.proxy", {
          allow: "ALLOW",
          deny: "DENY",
          if_priority_lowered: "IF_PRIORITY_LOWERED",
        });
        break;
      default:
        throw new ApiError(400, "未處理的 AndroidNotification key：" + key);
    }
  }
  if (!Object.keys(result).length) throw new ApiError(400, "AndroidNotification 至少要包含一個欄位。");
  return result;
}

function validateLightSettings(value) {
  const settings = jsonObject(value, "AndroidNotification.lightSettings");
  const allowedKeys = new Set(["color", "lightOnDurationMillis", "lightOffDurationMillis"]);
  for (const key of Object.keys(settings)) {
    if (!allowedKeys.has(key)) throw new ApiError(400, "不支援的 LightSettings key：" + key);
  }
  if (!["color", "lightOnDurationMillis", "lightOffDurationMillis"].every((key) => Object.hasOwn(settings, key))) {
    throw new ApiError(400, "lightSettings 需要 color、lightOnDurationMillis、lightOffDurationMillis。");
  }
  return {
    color: colorFromHex(settings.color),
    light_on_duration: millisecondDuration(settings.lightOnDurationMillis, "LightSettings.lightOnDurationMillis"),
    light_off_duration: millisecondDuration(settings.lightOffDurationMillis, "LightSettings.lightOffDurationMillis"),
  };
}

function androidMessagePriority(value) {
  return enumValue(value, "AndroidConfig.priority", { high: "HIGH", normal: "NORMAL" });
}

function notificationPriority(value) {
  return enumValue(value, "AndroidNotification.priority", {
    min: "PRIORITY_MIN",
    low: "PRIORITY_LOW",
    default: "PRIORITY_DEFAULT",
    high: "PRIORITY_HIGH",
    max: "PRIORITY_MAX",
  });
}

function enumValue(value, name, values) {
  if (typeof value !== "string" || !Object.hasOwn(values, value)) {
    throw new ApiError(400, name + " 格式錯誤。");
  }
  return values[value];
}

function requiredBoolean(value, name) {
  if (typeof value !== "boolean") throw new ApiError(400, name + " 必須是 boolean。");
  return value;
}

function ttlDuration(value) {
  const milliseconds = integer(value, "AndroidConfig.ttl", 0, MAX_ANDROID_TTL_MILLIS);
  return String(Math.floor(milliseconds / 1_000)) + "s";
}

function millisecondDurations(value, name) {
  if (!Array.isArray(value) || !value.length) throw new ApiError(400, name + " 必須是至少一個毫秒數值的陣列。");
  return value.map((item, index) => millisecondDuration(item, name + "[" + index + "]"));
}

function millisecondDuration(value, name) {
  const milliseconds = finiteNumber(value, name, 0, MAX_ANDROID_TTL_MILLIS);
  const seconds = milliseconds / 1_000;
  return String(seconds) + "s";
}

function timestampString(value, name) {
  if (typeof value !== "string" || !value.trim()) throw new ApiError(400, name + " 必須是 RFC 3339 日期時間。");
  const timestamp = new Date(value);
  if (!Number.isFinite(timestamp.getTime())) throw new ApiError(400, name + " 必須是有效日期時間。");
  return timestamp.toISOString();
}

function stringArray(value, name) {
  if (!Array.isArray(value) || value.some((item) => typeof item !== "string")) {
    throw new ApiError(400, name + " 必須是字串陣列。");
  }
  return value;
}

function colorFromHex(value) {
  const color = requiredString(value, "LightSettings.color", 9);
  const match = /^#([0-9a-f]{6})([0-9a-f]{2})?$/i.exec(color);
  if (!match) throw new ApiError(400, "LightSettings.color 必須是 #rrggbb 或 #rrggbbaa。");
  const rgb = match[1];
  const result = {
    red: parseInt(rgb.slice(0, 2), 16) / 255,
    green: parseInt(rgb.slice(2, 4), 16) / 255,
    blue: parseInt(rgb.slice(4, 6), 16) / 255,
  };
  if (match[2]) result.alpha = parseInt(match[2], 16) / 255;
  return result;
}

export async function getGoogleAccessToken(env) {
  if (serviceAccessToken?.expiresAt > Date.now() + 60_000) return serviceAccessToken.value;
  const serviceAccount = parseServiceAccount(requiredEnvironment(env, "FIREBASE_SERVICE_ACCOUNT_JSON"));
  const now = Math.floor(Date.now() / 1_000);
  const assertion = await signServiceAccountJwt(serviceAccount, now);
  const body = new URLSearchParams({
    grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
    assertion,
  });
  const response = await fetch(GOOGLE_TOKEN_ENDPOINT, {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body,
  });
  const data = await response.json().catch(() => ({}));
  if (!response.ok || typeof data.access_token !== "string") {
    throw new ApiError(503, "無法取得 Firebase 伺服器憑證。請確認 Cloudflare Secret 與 service account 權限。");
  }
  serviceAccessToken = {
    value: data.access_token,
    expiresAt: Date.now() + Math.max(60, Number(data.expires_in) || 3_600) * 1_000,
  };
  return serviceAccessToken.value;
}

function parseServiceAccount(value) {
  try {
    const account = JSON.parse(value);
    if (typeof account.client_email !== "string" || typeof account.private_key !== "string" || account.type !== "service_account") {
      throw new Error("missing service account fields");
    }
    return account;
  } catch {
    throw new ApiError(500, "Cloudflare 的 FIREBASE_SERVICE_ACCOUNT_JSON Secret 格式錯誤。");
  }
}

async function signServiceAccountJwt(account, now) {
  const encodedHeader = base64UrlEncode(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const encodedPayload = base64UrlEncode(JSON.stringify({
    iss: account.client_email,
    scope: GOOGLE_SCOPES,
    aud: GOOGLE_TOKEN_ENDPOINT,
    iat: now,
    exp: now + 3_600,
  }));
  const signingInput = `${encodedHeader}.${encodedPayload}`;
  let privateKey;
  try {
    privateKey = await crypto.subtle.importKey(
      "pkcs8",
      pemToBytes(account.private_key),
      { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
      false,
      ["sign"],
    );
  } catch {
    throw new ApiError(500, "service account private key 無法使用。");
  }
  const signature = await crypto.subtle.sign(
    { name: "RSASSA-PKCS1-v1_5" },
    privateKey,
    new TextEncoder().encode(signingInput),
  );
  return `${signingInput}.${base64UrlEncode(new Uint8Array(signature))}`;
}

export async function listRegisteredDevices(env, accessToken) {
  const registrations = await fetchDeviceRegistrations(env, accessToken);
  return [...registrations.values()]
    .map(({ id, deviceName, model, appVersion, updatedAt }) => ({ id, deviceName, model, appVersion, updatedAt }))
    .sort((left, right) => right.updatedAt - left.updatedAt);
}

async function fetchDeviceRegistrations(env, accessToken) {
  const databaseUrl = new URL(requiredEnvironment(env, "FIREBASE_DATABASE_URL"));
  databaseUrl.pathname = `${databaseUrl.pathname.replace(/\/$/, "")}/notificationTestDevices.json`;
  databaseUrl.searchParams.set("access_token", accessToken);
  const response = await fetch(databaseUrl.toString());
  const body = await response.json().catch(() => null);
  if (!response.ok) {
    throw new ApiError(503, "無法讀取 Firebase 已註冊裝置。請確認 Realtime Database 已建立與 service account 權限。");
  }
  const registrations = new Map();
  if (!isPlainObject(body)) return registrations;

  for (const [id, value] of Object.entries(body)) {
    if (!/^[A-Za-z0-9_-]{1,128}$/.test(id) || !isPlainObject(value)) continue;
    if (value.platform !== "ios" || typeof value.fcmToken !== "string" || !value.fcmToken.trim()) continue;
    registrations.set(id, {
      id,
      fcmToken: value.fcmToken,
      deviceName: safeText(value.deviceName, "未命名 iPhone", 128),
      model: safeText(value.model, "iPhone", 64),
      appVersion: safeText(value.appVersion, "unknown", 64),
      updatedAt: Number.isFinite(value.updatedAt) ? value.updatedAt : 0,
    });
  }
  return registrations;
}

function selectTargetRegistrations(deviceIds, registrations) {
  const targets = deviceIds.map((id) => registrations.get(id)).filter(Boolean);
  if (targets.length !== deviceIds.length) {
    throw new ApiError(404, "選擇的裝置已不存在或尚未完成 Firebase 註冊，請重新整理清單。");
  }
  return targets;
}

async function sendTokenMessage(target, index, input, accessToken, projectId) {
  const message = {
    token: target.fcmToken,
    ...(Object.keys(input.customPushBody).length ? { data: input.customPushBody } : {}),
    ...(input.apns ? { apns: input.apns } : {}),
    ...(input.android ? { android: input.android } : {}),
  };
  const response = await fetch(`https://fcm.googleapis.com/v1/projects/${encodeURIComponent(projectId)}/messages:send`, {
    method: "POST",
    headers: {
      Authorization: `Bearer ${accessToken}`,
      "Content-Type": "application/json; charset=UTF-8",
    },
    body: JSON.stringify({ message }),
  });
  const data = await response.json().catch(() => ({}));
  if (response.ok) {
    return {
      index,
      deviceId: target.id,
      deviceName: target.deviceName,
      success: true,
      messageId: data.name ?? null,
      fcmHttpStatus: response.status,
      fcmResponse: data,
      error: null,
    };
  }
  return {
    index,
    deviceId: target.id,
    deviceName: target.deviceName,
    success: false,
    messageId: null,
    fcmHttpStatus: response.status,
    fcmResponse: data,
    error: {
      code: data.error?.status ?? `HTTP_${response.status}`,
      message: data.error?.message ?? "FCM 無法接受此訊息。",
    },
  };
}

async function mapWithConcurrency(items, concurrency, mapper) {
  const results = new Array(items.length);
  let nextIndex = 0;
  const worker = async () => {
    while (nextIndex < items.length) {
      const index = nextIndex;
      nextIndex += 1;
      results[index] = await mapper(items[index], index);
    }
  };
  await Promise.all(Array.from({ length: Math.min(concurrency, items.length) }, worker));
  return results;
}

export function json(value, status = 200) {
  return new Response(JSON.stringify(value), {
    status,
    headers: { ...noStoreHeaders(), "Content-Type": "application/json; charset=UTF-8" },
  });
}

function noStoreHeaders() {
  return { "Cache-Control": "no-store", "X-Content-Type-Options": "nosniff" };
}

function requiredEnvironment(env, name) {
  const value = env[name];
  if (typeof value !== "string" || !value.trim()) throw new ApiError(500, `尚未設定 Cloudflare Secret：${name}。`);
  return value.trim();
}

function decodeJwtSegment(segment, name) {
  try {
    const value = JSON.parse(new TextDecoder().decode(base64UrlToBytes(segment)));
    if (!isPlainObject(value)) throw new Error("not object");
    return value;
  } catch {
    throw new ApiError(401, `Firebase 登入憑證 ${name} 格式錯誤。`);
  }
}

function base64UrlToBytes(value) {
  const padded = value.replace(/-/g, "+").replace(/_/g, "/") + "=".repeat((4 - (value.length % 4)) % 4);
  const raw = atob(padded);
  return Uint8Array.from(raw, (character) => character.charCodeAt(0));
}

function base64UrlEncode(value) {
  const bytes = typeof value === "string" ? new TextEncoder().encode(value) : value;
  let raw = "";
  for (const byte of bytes) raw += String.fromCharCode(byte);
  return btoa(raw).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/g, "");
}

function pemToBytes(pem) {
  const base64 = pem.replace(/-----BEGIN PRIVATE KEY-----|-----END PRIVATE KEY-----|\s/g, "");
  return base64UrlToBytes(base64.replace(/\+/g, "-").replace(/\//g, "_"));
}

function jsonObject(value, name) {
  if (!isPlainObject(value)) throw new ApiError(400, `${name} 必須是 JSON object。`);
  assertJson(value, name, 0);
  return value;
}

function assertJson(value, name, depth) {
  if (depth > 12) throw new ApiError(400, `${name} 巢狀層數過深。`);
  if (value === null || ["string", "number", "boolean"].includes(typeof value)) return;
  if (Array.isArray(value)) {
    value.forEach((item, index) => assertJson(item, `${name}[${index}]`, depth + 1));
    return;
  }
  if (!isPlainObject(value)) throw new ApiError(400, `${name} 不是有效 JSON 值。`);
  Object.entries(value).forEach(([key, item]) => {
    if (key.length > 256) throw new ApiError(400, `${name} 的 key 過長。`);
    assertJson(item, `${name}.${key}`, depth + 1);
  });
}

function requiredString(value, name, maxLength) {
  if (typeof value !== "string" || !value.trim() || value.length > maxLength) {
    throw new ApiError(400, `${name} 必須是 ${maxLength} 字元內的非空字串。`);
  }
  return value;
}

function integer(value, name, min, max) {
  if (!Number.isInteger(value) || value < min || value > max) {
    throw new ApiError(400, `${name} 必須是 ${min} 到 ${max} 的整數。`);
  }
  return value;
}

function finiteNumber(value, name, min = -Number.MAX_VALUE, max = Number.MAX_VALUE) {
  if (typeof value !== "number" || !Number.isFinite(value) || value < min || value > max) {
    throw new ApiError(400, `${name} 格式錯誤。`);
  }
  return value;
}

function safeText(value, fallback, maxLength) {
  return typeof value === "string" && value.trim() ? value.slice(0, maxLength) : fallback;
}

function isPlainObject(value) {
  return value !== null && typeof value === "object" && !Array.isArray(value);
}

function bytesOf(value) {
  return new TextEncoder().encode(JSON.stringify(value)).byteLength;
}
