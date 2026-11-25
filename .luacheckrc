std = "lua51"
max_line_length = 160
files["Locale.lua"] = { max_line_length = false }
self = false
ignore = { "212/_", "212/self", "213", "211/ADDON" }
globals = { "WayfinderGraphs", "WayfinderDB", "WayfinderCharDB", "SLASH_WAYFINDER1", "SLASH_WAYFINDER2", "SlashCmdList" }
read_globals = {
  "CreateFrame", "C_Timer", "C_Map", "CreateVector2D", "CreateFromMixins", "MapCanvasDataProviderMixin", "WorldMapFrame",
  "TomTom", "GetUnitSpeed", "IsMounted", "GetLocale", "GetTime", "issecretvalue", "format", "print", "unpack", "time",
  "debugprofilestop", "geterrorhandler", "IsSwimming", "C_Navigation", "C_SuperTrack", "UiMapPoint", "WorldFrame", "GetCameraZoom", "IsInInstance", "IsControlKeyDown", "IsMetaKeyDown", "GameTooltip", "C_AddOns", "GetPlayerFacing", "GetCVar", "GetMinimapShape", "Minimap", "C_Minimap", "UIParent",
}
files["Data/*.lua"] = { max_line_length = false }
