-- Safe client-visible settings only. No secrets belong here.
Config = Config or {}
Config.Version = '1.1.0'
Config.Debug = false
Config.Client = { DefaultPosition = 'top', DefaultDurationMs = 5000, MaxDurationMs = 15000 }
