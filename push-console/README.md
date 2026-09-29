# NotificationTest Push Console

這是 `NotificationTest` 的私人 FCM 推播測試後台。它採用標準的「裝置註冊 → 後端直發」流程：App 將最新 FCM registration token 註冊到 Firebase Realtime Database；後台只顯示裝置資訊，token 永遠不進瀏覽器；Cloudflare 的受保護後端讀取 token 後，以 Firebase FCM HTTP v1 API 直接發送。

```text
iPhone NotificationTest
  ├─ 取得 FCM registration token
  ├─ Firebase Anonymous Auth
  └─ Realtime Database：寫入自己的裝置註冊紀錄
                                      │
你的瀏覽器 ─ Google 登入 ─ Cloudflare Pages Console
                                      │
                            Cloudflare Pages Function
                              ├─ 讀取已註冊裝置
                              └─ FCM HTTP v1 直發 token ─ APNs ─> iPhone
```

Firebase 不提供可讓後台列出所有 FCM token 的 API；這些 token 只會發給對應 App instance。因此「App 主動將最新 token 上傳到自己的後端資料庫」才是標準做法。Firebase 也建議在 App 啟動與 token 更新時，將 registration 資訊和更新時間同步到伺服器。[FCM token 管理建議](https://firebase.google.com/docs/cloud-messaging/manage-tokens)

## Android 固定欄位

後台的 Android 區塊將 [AndroidConfig](https://firebase.google.com/docs/reference/admin/node/firebase-admin.messaging.androidconfig)、[AndroidNotification](https://firebase.google.com/docs/reference/admin/node/firebase-admin.messaging.androidnotification)、[AndroidFcmOptions](https://firebase.google.com/docs/reference/admin/node/firebase-admin.messaging.androidfcmoptions) 的固定欄位拆成可勾選控制項；未勾選的 key 不會傳送。

介面使用這三份 Admin Node reference 所定義的 camelCase 名稱與資料型別，例如 `ttl` 使用毫秒、`imageUrl` 使用 URL、`eventTimestamp` 使用日期時間。Pages Function 會在發送前轉換成 FCM HTTP v1 的 wire JSON（例如 `collapseKey` → `collapse_key`、`ttl` → Duration），因此可以安全地同時符合介面 reference 與實際 HTTP API。

## 費用

此版本不使用 Firebase Hosting、Cloud Functions 或 Blaze。Firebase 專案 `notification-6cb82` 可維持 **Spark 免費方案**；Realtime Database 的 Spark 額度包含 1 GB 儲存與每月 10 GB 下載流量，對少量自用測試充足。[Realtime Database 免費額度](https://firebase.google.com/docs/database/usage/billing)

Cloudflare Pages Functions 也是免費方案，個人測試額度目前為每天 100,000 個 request、每次 10 ms CPU。[Cloudflare 免費限制](https://developers.cloudflare.com/workers/platform/limits/)

iCloud+ 不參與此架構；它不提供安全的後端運算、資料庫或 FCM 伺服器憑證保存功能。

## 1. Firebase 一次性設定

### 1-1. 建立並鎖定 Realtime Database

1. 到 [Firebase Console](https://console.firebase.google.com/) 的 `notification-6cb82`。
2. 選 **Build → Realtime Database → Create Database**。
3. 選擇位置後，務必選 **Locked mode**，不要使用 Test mode。
4. 建立後進入 **Rules**，以 `firebase-realtime-database.rules.json` 的內容完整覆蓋並發布。

這組規則代表：

- App 必須已經 Firebase Authentication 登入。
- 每台 App 只能寫入自己的匿名 UID 路徑。
- App 完全不能讀取任何裝置 token。
- Cloudflare service account 以伺服器身分讀取資料庫，不受這些 client rules 限制。

Realtime Database rules 會在 Firebase 端強制執行；以 UID 分隔資料是官方建議的安全模型。[Realtime Database rules](https://firebase.google.com/docs/database/security)

### 1-2. 啟用兩種 Firebase Authentication

到 **Authentication → Sign-in method**，啟用：

1. **Google**：供你的網頁後台登入。
2. **Anonymous**：供 `NotificationTest` 在不加入帳密 UI 的情況下，安全寫入自己的裝置註冊紀錄。

App 已加入 `FirebaseAuth` 並會在取得 FCM token 時匿名登入；Firebase 支援匿名使用者配合 Security Rules 保存受保護資料。[Anonymous Auth for Apple platforms](https://firebase.google.com/docs/auth/ios/anonymous-auth)

### 1-3. 建立 Web App 設定

1. 到 **Project settings → General → Your apps**。
2. 新增 **Web app**，名稱可填 `NotificationTest Push Console`。
3. 將 Web SDK config 的 `apiKey`、`authDomain`、`projectId`、`appId` 填入 `public/console-config.js`。

請由 `public/console-config.example.js` 複製建立 `console-config.js`。它是公開 Web App 識別資料，已被 Git 忽略；絕不可放入 service-account JSON 或 APNs `.p8`。

### 1-4. 將 APNs 交給 Firebase

1. Apple Developer → **Certificates, Identifiers & Profiles → Keys**，建立已開啟 **Apple Push Notifications service (APNs)** 的 `.p8` key。
2. Firebase **Project settings → Cloud Messaging → iOS app configuration**。
3. 為 `com.tyk.NotificationTest` 上傳 `.p8`、填入 Key ID 與 Apple Team ID。

APNs key 只留在 Firebase；不要上傳 Cloudflare、Git 或網站。

### 1-5. 建立 Cloudflare 專用 service-account key

1. Firebase **Project settings → Service accounts**。
2. 按 **Generate new private key** 下載 JSON。
3. 到 Google Cloud IAM，確認此 service account 具備：
   - **Firebase Cloud Messaging API Admin**
   - **Firebase Realtime Database Admin**
4. 下一節設定 Cloudflare Secret 時貼上完整 JSON；不要把檔案放進專案或 commit。

後端使用這把 key 產生短效 OAuth token，同時讀取 Realtime Database 與呼叫 [FCM HTTP v1 API](https://firebase.google.com/docs/cloud-messaging/send/v1-api)。

## 2. 部署到免費 Cloudflare Pages

下列指令在 `push-console` 資料夾執行。範例專案名稱為 `notificationtest-push-console`；若已被使用，改為自己的唯一名稱並在每個指令中一致替換。

1. 安裝並登入：

   ```sh
   cd /Users/tyk/App/NotificationTest/push-console
   npm install
   npx wrangler login
   ```

2. 建立 Pages 專案：

   ```sh
   npx wrangler pages project create notificationtest-push-console --production-branch main
   ```

3. 設定 Secret。第一個輸入你自己登入後台的 Google email；第二個貼上完整 service-account JSON：

   ```sh
   npx wrangler pages secret put PUSH_CONSOLE_ALLOWED_EMAIL --project-name notificationtest-push-console
   npx wrangler pages secret put FIREBASE_SERVICE_ACCOUNT_JSON --project-name notificationtest-push-console
   ```

4. 部署網站與三個後端 endpoint（`/api/devices`、`/api/send`、`/api/formats`）：

   ```sh
   npx wrangler pages deploy public --project-name notificationtest-push-console
   ```

5. 從輸出取得 `https://你的名稱.pages.dev`，到 Firebase **Authentication → Settings → Authorized domains** 加入完整網域（不含 `https://`）。

網站畫面可公開開啟，但兩個 API 都會驗證 Firebase ID token 的簽章、project、到期時間與 `PUSH_CONSOLE_ALLOWED_EMAIL`。所以只有你能讀取裝置清單或發送推播。

## 3. 第一次直接發送

1. 在實體 iPhone 安裝新版 `NotificationTest`。
2. 開啟 App：它取得/更新 FCM token 後，會匿名登入 Firebase 並寫入自己的 Realtime Database 裝置紀錄。
3. 開啟 Pages 網址，以指定 Google email 登入。
4. 在「已註冊 iOS 裝置」清單勾選要測的裝置；按「重新整理」可讀最新資料。
5. 勾選要測的 `ApnsConfig.headers`、`ApnsConfig.payload.aps` 欄位；未勾選的一律不送。
6. 在 **CustomPushBody** 填 App 自訂 JSON，並按「發送測試推播」。

後台回傳的成功代表 FCM 已接受目標 token；這不是 iPhone 已經顯示通知的保證。推播顯示仍取決於 APNs、系統通知權限、裝置狀態與 payload 條件。

「成功發送格式」會由受保護的 `/api/formats` 寫入 Realtime Database，並以後台登入的 Firebase 帳號分開保存。資料不包含裝置選取或 FCM token；每個帳號只保留最新 3 筆，因此不同裝置登入同一帳號時會看到相同格式。

## Payload 欄位

每個 Apple 官方欄位必須勾選才會寫入 payload。後端會驗證 key、型別、APNs 4 KB payload 上限與 FCM data key 限制。

| 區塊 | 支援欄位 |
| --- | --- |
| `ApnsConfig.headers` | `apns-id`、`apns-expiration`、`apns-priority`、`apns-topic`、`apns-collapse-id`、`apns-push-type` |
| `aps` | `alert`、`badge`、`sound`、`thread-id`、`category`、`content-available`、`mutable-content`、`target-content-id`、`interruption-level`、`relevance-score`、`filter-criteria` |
| Live Activity `aps` | `stale-date`、`content-state`、`timestamp`、`event`、`dismissal-date`、`attributes-type`、`attributes` |
| `alert` dictionary | `title`、`subtitle`、`body`、`launch-image`、`title-loc-key`、`title-loc-args`、`subtitle-loc-key`、`subtitle-loc-args`、`loc-key`、`loc-args` |
| critical `sound` dictionary | `critical`、`name`、`volume` |

Apple 規格參考：[APNs request headers](https://developer.apple.com/documentation/usernotifications/sending-notification-requests-to-apns)、[remote notification payload keys](https://developer.apple.com/documentation/usernotifications/generating-a-remote-notification)。FCM 代管 `:method`、`:path`、`authorization`，因此不提供覆寫。

`CustomPushBody` 會轉為 FCM `data`。在 iOS 的 APNs payload 中，它是與 `aps` 同層的自訂 key；數字和布林值會依 FCM 規則轉為字串。

## 日後更新

```sh
cd /Users/tyk/App/NotificationTest/push-console
npm run check
npx wrangler pages deploy public --project-name notificationtest-push-console
```

只有 service-account key 輪替時，才需要重新執行 `pages secret put FIREBASE_SERVICE_ACCOUNT_JSON`；輪替完成後請在 Google Cloud 停用舊 key。
