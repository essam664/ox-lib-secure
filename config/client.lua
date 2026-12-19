-- Shared (client + server) safe settings only. No secrets belong here:
-- this file ships to every player.
Config = Config or {}
Config.Version = '2.0.0'
Config.Debug = false

Config.Client = {
    DefaultPosition = 'top-right',
    DefaultDurationMs = 5000,
    MaxDurationMs = 15000
}

-- Notification bridge: when enabled and the resource is started, every
-- notification (internal + lib.notify) is rendered by a3mk_notify through
-- exports['a3mk_notify']:Notify(...). If it is missing/stopped, the internal
-- black/red glass UI is used instead. Critical notifications always stay
-- internal (they need the modal). Server convar override (replicated):
--   setr ox_lib_secure_notify_bridge "internal"    -- force internal UI
--   setr ox_lib_secure_notify_bridge "a3mk_notify" -- force bridge resource
Config.NotifyBridge = {
    Enabled = true,
    Resource = 'a3mk_notify'
}

-- lib alias policy for import.lua consumers:
--   'auto'  (default) SecureLib always; `lib` is only set when no other
--           resource (official ox_lib) already defined it in that resource.
--   'never' only SecureLib, never touch `lib`.
--   'force' overwrite `lib` even if official ox_lib defined it (dangerous).
-- Per-server override (replicated convar): setr ox_lib_secure_lib_alias "never"
-- Per-resource override: set OX_SECURE_LIB_ALIAS = 'never' before the import.
Config.LibAlias = 'auto'
