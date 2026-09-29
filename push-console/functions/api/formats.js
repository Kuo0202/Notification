import {
  ApiError,
  getGoogleAccessToken,
  json,
  rejectCrossOriginRequest,
  verifyConsoleOperator,
} from "./send.js";

const MAX_SUCCESSFUL_FORMATS = 3;
const MAX_FORMAT_BYTES = 48_000;

export async function onRequestGet(context) {
  try {
    rejectCrossOriginRequest(context.request);
    const operator = await verifyConsoleOperator(context.request, context.env);
    const accessToken = await getGoogleAccessToken(context.env);
    return json({ formats: await readFormats(context.env, accessToken, operator.uid) });
  } catch (error) {
    return apiErrorResponse(error, "暫時無法讀取成功發送格式。");
  }
}

export async function onRequestPost(context) {
  try {
    rejectCrossOriginRequest(context.request);
    const operator = await verifyConsoleOperator(context.request, context.env);
    const format = validateFormat(await readJsonBody(context.request));
    const accessToken = await getGoogleAccessToken(context.env);
    const id = crypto.randomUUID();
    const record = { id, createdAt: Date.now(), ...format };

    await patchFormats(context.env, accessToken, operator.uid, { [id]: record });
    const formats = await readFormats(context.env, accessToken, operator.uid);
    const expiredIDs = formats.slice(MAX_SUCCESSFUL_FORMATS).map((item) => item.id);
    if (expiredIDs.length) {
      await patchFormats(
        context.env,
        accessToken,
        operator.uid,
        Object.fromEntries(expiredIDs.map((expiredID) => [expiredID, null])),
      );
    }

    return json({ formats: formats.slice(0, MAX_SUCCESSFUL_FORMATS) });
  } catch (error) {
    return apiErrorResponse(error, "暫時無法同步成功發送格式。");
  }
}

export function onRequestOptions() {
  return new Response(null, { status: 204, headers: noStoreHeaders() });
}

async function readJsonBody(request) {
  const contentLength = Number(request.headers.get("Content-Length") ?? 0);
  if (contentLength > MAX_FORMAT_BYTES + 4_000) throw new ApiError(413, "成功格式內容過大。");
  try {
    return await request.json();
  } catch {
    throw new ApiError(400, "成功格式必須是 JSON。");
  }
}

function validateFormat(data) {
  if (!isPlainObject(data)) throw new ApiError(400, "成功格式內容錯誤。");
  const format = {
    pushTitle: limitedString(data.pushTitle, "pushTitle", 2_000),
    pushContent: limitedString(data.pushContent, "pushContent", 2_000),
    hasMappedPushPresentation: typeof data.hasMappedPushPresentation === "boolean"
      ? data.hasMappedPushPresentation
      : false,
    customPushBodyEditor: limitedString(data.customPushBodyEditor, "CustomPushBody", 32_000),
    apns: optionalObject(data.apns, "ApnsConfig"),
    android: optionalObject(data.android, "AndroidConfig"),
  };
  if (byteLength(format) > MAX_FORMAT_BYTES) {
    throw new ApiError(413, "成功格式內容過大，無法同步。");
  }
  return format;
}

function limitedString(value, name, maxLength) {
  if (typeof value !== "string" || value.length > maxLength) {
    throw new ApiError(400, `${name} 格式錯誤。`);
  }
  return value;
}

function optionalObject(value, name) {
  if (value === null || value === undefined) return null;
  if (!isPlainObject(value)) throw new ApiError(400, `${name} 格式錯誤。`);
  return value;
}

async function readFormats(env, accessToken, uid) {
  const response = await fetch(formatsURL(env, accessToken, uid));
  const body = await response.json().catch(() => null);
  if (!response.ok) {
    throw new ApiError(503, "無法讀取 Firebase 成功格式紀錄。請確認 Realtime Database 設定。");
  }
  if (!isPlainObject(body)) return [];

  return Object.entries(body)
    .map(([id, value]) => normalizeStoredFormat(id, value))
    .filter(Boolean)
    .sort((left, right) => right.createdAt - left.createdAt || right.id.localeCompare(left.id));
}

async function patchFormats(env, accessToken, uid, changes) {
  const response = await fetch(formatsURL(env, accessToken, uid), {
    method: "PATCH",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(changes),
  });
  if (!response.ok) {
    throw new ApiError(503, "無法將成功格式寫入 Firebase。請確認 Realtime Database 設定。");
  }
}

function formatsURL(env, accessToken, uid) {
  if (typeof env.FIREBASE_DATABASE_URL !== "string" || !env.FIREBASE_DATABASE_URL) {
    throw new ApiError(500, "缺少 FIREBASE_DATABASE_URL 設定。");
  }
  let url;
  try {
    url = new URL(env.FIREBASE_DATABASE_URL);
  } catch {
    throw new ApiError(500, "FIREBASE_DATABASE_URL 設定錯誤。");
  }
  url.pathname = `${url.pathname.replace(/\/$/, "")}/notificationTestPushFormats/${encodeURIComponent(uid)}.json`;
  url.searchParams.set("access_token", accessToken);
  return url.toString();
}

function normalizeStoredFormat(id, value) {
  if (!isPlainObject(value)
    || typeof id !== "string"
    || typeof value.createdAt !== "number"
    || !Number.isFinite(value.createdAt)
    || typeof value.pushTitle !== "string"
    || typeof value.pushContent !== "string"
    || typeof value.customPushBodyEditor !== "string"
    || typeof value.hasMappedPushPresentation !== "boolean"
    || (value.apns !== null && !isPlainObject(value.apns))
    || (value.android !== null && !isPlainObject(value.android))) {
    return null;
  }
  return {
    id,
    createdAt: value.createdAt,
    pushTitle: value.pushTitle,
    pushContent: value.pushContent,
    hasMappedPushPresentation: value.hasMappedPushPresentation,
    customPushBodyEditor: value.customPushBodyEditor,
    apns: value.apns,
    android: value.android,
  };
}

function isPlainObject(value) {
  return value !== null && typeof value === "object" && !Array.isArray(value);
}

function byteLength(value) {
  return new TextEncoder().encode(JSON.stringify(value)).length;
}

function apiErrorResponse(error, fallbackMessage) {
  const status = Number.isInteger(error?.status) ? error.status : 500;
  const message = error instanceof Error ? error.message : fallbackMessage;
  if (status >= 500) console.error("Successful format sync failed", message);
  return json({ error: message }, status);
}

function noStoreHeaders() {
  return { "Cache-Control": "no-store" };
}
