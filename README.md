# ox_lib_secure

نظام أمان وصلاحيات وإشعارات عربية لمدينة FiveM، بثيم أحمر زجاجي شفاف.
**ده مش بديل `ox_lib`** ومش بيقدم `lib.notify`/`lib.inputDialog`/`lib.skillCheck`؛ سكربتاتك اللي بتستخدم ox_lib الرسمي لسه محتاجاه شغال زي ما هو، وده بيشتغل جنبه.

## التركيب
1. حط فولدر `ox_lib_secure` في `resources`.
2. في `server.cfg` بالترتيب: `ensure oxmysql` ثم `ensure ox_lib` (الرسمي) ثم `ensure ox_lib_secure` وبعدين باقي سكربتاتك.
3. اختياري: `set ox_lib_secure_discord_webhook "https://discord.com/api/webhooks/..."` و`add_ace group.admin ox_lib_secure.admin allow`.
4. جداول قاعدة البيانات بتتنشأ من `database/schema.sql` / migrations عند الإقلاع لو oxmysql جاهز؛ من غيره بيشتغل degraded وبيسجل تحذير.

## الربط
من أي سكربت سيرفر:
```lua
exports['ox_lib_secure']:Notify(source, { type = 'success', title = 'تم', body = 'العملية نجحت' })
exports['ox_lib_secure']:Broadcast({ type = 'system', title = 'المدينة', body = '...' })
local ok = exports['ox_lib_secure']:HasPermission(source, 'systems.manage')
```
أو سطر واحد في fxmanifest السكربت التاني: `shared_script '@ox_lib_secure/import.lua'` وبعدين `OxSecure.Notify(source, {...})` سيرفر و`OxSecure.NotifyClient({...})` عميل.

## أوامر
`/oxsecure status` و`/oxsecure test` (ACE `ox_lib_secure.admin` أو كونسول السيرفر).

## إنتاج
- `Config.Debug = false` افتراضيًا.
- مفيش أسرار في config: ويبهوك Discord من convar سيرفر بس، ومفتاح التشفير من متغير بيئة `OX_SECURE_MASTER_KEY` ولو مش موجود التشفير بيرفض بدل مفتاح افتراضي.
- سطح العميل->السيرفر صغير ومحدود المعدل؛ العميل ما يقدرش يشغّل إشعارات أو صلاحيات.
- حدود معروفة: التحقق static، والتشغيل داخل اللعبة على سيرفرك هو الحكم؛ issue رقم 1 (alarm clock) قديمة وغير مرتبطة بالسكربت.
