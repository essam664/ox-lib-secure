# ox_lib_secure v2.1.0

نظام أمان وصلاحيات وإشعارات عربية + مكتبة UI ووظائف بتوافق `ox_lib` (اسمها `SecureLib`)،
بثيم **أسود وأحمر زجاجي شفاف** (blur). بيشتغل **لوحده** أو **جنب `ox_lib` الرسمي** من غير تعارض.

> التوافق جزئي وعملي، مش 100%. الجدول تحت بيقول بالحرف إيه شغال وإيه جزئي وإيه مش موجود.
> أي سكربت بيستخدم وظائف ox_lib مش موجودة هنا لسه محتاج ox_lib الرسمي.

## التركيب

1. حط فولدر `ox_lib_secure` في `resources`.
2. `server.cfg` بالترتيب:
   ```cfg
   ensure oxmysql
   ensure ox_lib          # اختياري: الرسمي، لو سكربتاتك محتاجاه
   ensure a3mk_notify     # اختياري: إشعاراتك هتترندر بيه (انظر تحت)
   ensure ox_lib_secure
   ```
3. اختياري: `set ox_lib_secure_discord_webhook "https://discord.com/api/webhooks/..."`
   و`add_ace group.admin ox_lib_secure.admin allow`.
4. جداول قاعدة البيانات بتتنشأ من `database/schema.sql` / migrations عند الإقلاع لو oxmysql جاهز؛
   من غيره بيشتغل degraded وبيسجل تحذير.

## الربط في أي سكربت (سطر واحد)

في `fxmanifest.lua` بتاع السكربت المستهلك:

```lua
shared_script '@ox_lib_secure/import.lua'
```

ده بيعرّف `SecureLib` دايمًا. وبيعرّف `lib` **بس لو مفيش حد عرّفه قبله** في نفس السكربت:

- **لوحده** (من غير ox_lib الرسمي): `lib.notify(...)` وكل اللي تحت بيشتغل على طول.
- **جنب الرسمي**: لو السكربت محمّل `@ox_lib/init.lua` قبله، `lib` بتفضل بتاعة الرسمي ومش بتتداس،
  واستخدم `SecureLib.notify(...)` لو عايز نسختنا. الأحداث/الـexports/NUI كلها بأسماء `ox_lib_secure`
  فمفيش تصادم.
- التحكم: `OX_SECURE_LIB_ALIAS = 'never'` قبل الـimport في السكربت، أو
  `setr ox_lib_secure_lib_alias "never"` للسيرفر كله. `'force'` بيدوس على `lib` حتى لو رسمية (خطر، مش موصى بيه).

### أمثلة جاهزة للنسخ

```lua
-- عميل
lib.notify({ title = 'تم', description = 'العملية نجحت', type = 'success' })

local input = lib.inputDialog('بيانات', {
    { type = 'input', label = 'الاسم', required = true },
    { type = 'number', label = 'الكمية', default = 1, min = 1 },
    { type = 'select', label = 'النوع', options = { { value = 'a', label = 'أ' } } },
    { type = 'checkbox', label = 'موافق' },
})
if input then print(input[1], input[2]) end

local ok = lib.alertDialog({ header = 'تأكيد', content = 'متأكد؟', cancel = true })
-- ok = 'confirm' | 'cancel'

lib.registerContext({
    id = 'main_menu', title = 'القائمة',
    options = {
        { title = 'خيار', description = 'وصف', icon = 'box',
          onSelect = function() print('اختار') end },
        { title = 'قائمة فرعية', menu = 'sub_menu' },
    }
})
lib.showContext('main_menu')

if lib.progressBar({ duration = 3000, label = 'جاري...', canCancel = true,
                     disable = { move = true, combat = true } }) then print('خلص') end

if lib.skillCheck('medium', { 'e' }) then print('نجح') end

lib.showTextUI('[E] افتح')
-- lib.hideTextUI()

local zone = lib.zones.sphere({
    coords = vec3(0.0, 0.0, 70.0), radius = 3.0,
    onEnter = function() print('دخل') end,
    onExit = function() print('خرج') end,
})
-- zone:remove()
```

```lua
-- سيرفر
lib.notify(source, { title = 'أهلًا', description = '...', type = 'info' })
lib.callback.register('my:getData', function(source, id)
    -- لازم تتحقق من source والمدخلات بنفسك: العميل مش موثوق
    return { id = id }
end)
```

```lua
-- عميل: استدعاء كول باك السيرفر
local data = lib.callback.await('my:getData', false, 5)
lib.callback('my:getData', false, function(data) print(data) end, 5)
-- سيرفر -> عميل
-- عميل: lib.callback.register('my:ping', function() return 'pong' end)
-- سيرفر: local res = lib.callback.await('my:ping', source)
```

من غير import، exports مباشرة (callback style):
`exports['ox_lib_secure']:InputDialog(title, rows, cb)`، `AlertDialog(data, cb)`،
`ShowContext(data, cb)`، `ProgressBar(data, cb)`، `ProgressCircle(data, cb)`،
`SkillCheck(difficulty, inputs, cb)`، `ShowTextUI(text, options)`، `HideTextUI()`،
و`Notify`/`Broadcast`/`HasPermission`/`GetPlayerRole`/`CheckRateLimit`/`IsReady`/`GetVersion` (سيرفر).

## جدول التوافق مع ox_lib

| الوظيفة | الحالة | ملحوظات |
|---|---|---|
| `lib.notify` (عميل + سيرفر) | ✅ متوافق | title/description/type/duration/position/icon؛ بيترندر بـa3mk_notify لو مربوط |
| `lib.inputDialog` | ✅ متوافق | input/number/checkbox/select/slider/color/date/time/textarea؛ required؛ allowCancel. `multi-select` و`date` بـformat مخصص: جزئي |
| `lib.alertDialog` | ✅ متوافق | header/content/centered/cancel/labels؛ بيرجع `'confirm'`/`'cancel'` |
| `lib.registerContext` / `showContext` / `hideContext` | ✅ متوافق | onSelect/event/serverEvent/menu فرعي/رجوع/metadata/progress/disabled/readOnly؛ أسهم+Enter+Esc+ماوس. الأيقونات مجموعة ثابتة (مش Font Awesome كاملة) |
| `lib.progressBar` / `progressCircle` | ✅ متوافق | duration/label/canCancel (X)/useWhileDead/disable{move,car,combat,mouse}/anim/prop. مفيش `position` مخصص |
| `lib.progressActive` / `cancelProgress` | ✅ | |
| `lib.skillCheck` | ⚠️ جزئي | easy/medium/hard أو `{areaSize, speedMultiplier}` ومراحل متعددة ومفاتيح؛ الشكل والسرعة تقريبية مش نسخة طبق الأصل، والنتيجة عميل فقط |
| `lib.callback` / `callback.await` / `callback.register` | ✅ متوافق | عميل↔سيرفر، delay throttle، timeout 10 ثواني، rate limit سيرفر 30/10ث لكل لاعب |
| `lib.zones.sphere/box/poly` | ⚠️ جزئي | onEnter/onExit/inside/remove/contains؛ فحص كل 200ms (inside مش كل فريم)، مفيش debug رسم |
| `lib.points.new` | ⚠️ جزئي | distance/onEnter/onExit/nearby/currentDistance/remove؛ فحص 200ms |
| `lib.showTextUI` / `hideTextUI` / `isTextUIOpen` | ✅ | position: right-center/left-center/top-center/bottom-center |
| `lib.requestAnimDict/Model/AnimSet/TextureDict/NamedPtfxAsset/WeaponAsset` | ✅ | timeout اختياري |
| `lib.addKeybind` | ⚠️ جزئي | name/description/defaultKey/onPressed/onReleased |
| `lib.addCommand` (سيرفر) | ⚠️ جزئي | restricted بـACE `command.<name>`؛ مفيش تحقق params |
| `lib.setClipboard` | ✅ | |
| `lib.print.*` | ⚠️ جزئي | info/warn/error/debug |
| `lib.locale` / ترجمة | ❌ مش موجود | |
| `lib.registerRadial` / `registerMenu` (القديمة) | ❌ مش موجود | استخدم context |
| `lib.cache` / `lib.class` / utils (table/string/math) | ❌ مش موجود | |
| `lib.cron` / `lib.versionCheck` / `lib.getNearbyPlayers` إلخ | ❌ مش موجود | |
| Markdown في الوصف/المحتوى | ❌ | نص عادي فقط (أأمن ضد XSS) |

## ربط الإشعارات بـ a3mk_notify

في `config/client.lua`: `Config.NotifyBridge = { Enabled = true, Resource = 'a3mk_notify' }`.
لو `a3mk_notify` شغال، كل إشعار عادي (داخلي أو `lib.notify`) بيتبعت
`exports['a3mk_notify']:Notify(data)`؛ لو غايب/وقف/غلط، الواجهة الداخلية الأسود/أحمر بتشتغل fallback.
الإشعارات `critical` بتفضل داخلية دايمًا لأنها modal. إلغاء/فرض من السيرفر:
`setr ox_lib_secure_notify_bridge "internal"` أو `"a3mk_notify"`.

## الثيم

أسود وأحمر زجاجي شفاف بـblur في كل الأسطح (إشعارات/حوارات/قوائم/progress/skill/textUI)،
الألوان كلها CSS variables في أول `html/css/style.css` (`--sl-*`)، ومفيش خطوط/أيقونات من CDN.

## أوامر وأمان

- `/oxsecure status` و`/oxsecure test` (ACE `ox_lib_secure.admin` أو كونسول السيرفر).
- `Config.Debug = false` افتراضيًا، ولوجات العميل ورا Debug.
- مفيش أسرار في config: ويبهوك Discord من convar سيرفر `ox_lib_secure_discord_webhook`،
  ومفتاح التشفير من متغير بيئة `OX_SECURE_MASTER_KEY` ولو مش موجود التشفير بيرفض بدل مفتاح افتراضي.
- سطح العميل->السيرفر محدود المعدل؛ الكول باكس بتتحقق من الحجم والمعدل، لكن handler بتاعك
  لازم يتحقق من `source` والصلاحيات بنفسه. نتيجة skillCheck من العميل مش إثبات لعب نزيه.
- NUI: النص بـ`textContent` فقط، أيقونات whitelist، فوكس بمالك واحد وبيتحرر عند الإغلاق/إيقاف المورد،
  وطلبات الواجهة في طابور (modal واحد في المرة) وبتتلغي لو السكربت المستهلك وقف.
- حدود معروفة: التحقق static + محاكاة Lua محلية؛ التشغيل داخل اللعبة على سيرفرك هو الحكم.

## فصل الشخصيات (citizenid) — v2.1.0

- الصلاحيات/الأدوار هنا **أدوار إدارة حسابية** (مالك/أدمن/مودريتور: لوحة، لوجات، حظر) =
  استثناء موثق زي ACE: بتفضل على كل شخصيات نفس الحساب قصدًا، والحظر كمان حسابي.
  مافيش في الريسورس حالة/ميزة/إعدادات شخصية أصلًا، فمافيش حاجة تتسرب بين كركترات.
- إصلاح تسريب حقيقي: دور الإدارة كان بيتحفظ في DB بمفتاح `source` (رقم جلسة مؤقت
  بيُعاد استخدامه) فكان ممكن يروح لحساب تاني خالص. من v2.1.0 المفتاح معرف الحساب
  (`discord:`/`license:`/...) مع migration `016_player_roles_identifier`.
  **صفوف الأدوار القديمة من غير identifier بتتجاهل — عيّن الدور من جديد لصاحبه مرة واحدة.**
- تبديل الشخصية بيقفل كل واجهات الكلاينت (dialog/context/progress/skill/textUI/لوحة)
  ويلغي الطلبات المعلقة، ودور الإدارة بيتعاد تحميله من DB عند تحميل الشخصية للتحقق.
  issue رقم 1 (alarm clock) قديمة وغير مرتبطة بالسكربت.
