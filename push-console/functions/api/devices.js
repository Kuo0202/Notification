import {
  getGoogleAccessToken,
  json,
  listRegisteredDevices,
  rejectCrossOriginRequest,
  verifyConsoleOperator,
} from "./send.js";

export async function onRequestGet(context) {
  try {
    rejectCrossOriginRequest(context.request);
    await verifyConsoleOperator(context.request, context.env);
    const accessToken = await getGoogleAccessToken(context.env);
    const devices = await listRegisteredDevices(context.env, accessToken);
    return json({ devices });
  } catch (error) {
    const status = Number.isInteger(error?.status) ? error.status : 500;
    const message = error instanceof Error ? error.message : "暫時無法取得已註冊裝置。";
    return json({ error: message }, status);
  }
}
