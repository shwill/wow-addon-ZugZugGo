std = "lua51"
max_line_length = 160
files["Locale.lua"] = { max_line_length = false }
self = false
ignore = { "212/_", "212/self", "213", "211/ADDON" }
globals = { "WayfinderGraphs", "WayfinderTransit", "WayfinderDB", "WayfinderCharDB", "SLASH_WAYFINDER1", "SLASH_WAYFINDER2", "SlashCmdList", "Wayfinder", "TomTom", "SLASH_WAYFINDER_WAY1" }
read_globals = {
  "CreateFrame", "C_Timer", "C_Map", "CreateVector2D", "CreateFromMixins", "MapCanvasDataProviderMixin", "WorldMapFrame",
  "GetUnitSpeed", "IsMounted", "GetLocale", "GetTime", "issecretvalue", "format", "print", "unpack", "time",
  "debugprofilestop", "geterrorhandler", "IsSwimming", "C_Navigation", "C_SuperTrack", "UiMapPoint", "WorldFrame", "GetCameraZoom", "IsInInstance", "IsControlKeyDown", "IsMetaKeyDown", "GameTooltip", "C_AddOns", "GetPlayerFacing", "GetCVar", "GetServerTime", "GetUnitSpeed", "PlaySound", "SOUNDKIT", "UIErrorsFrame", "UnitOnTaxi", "UnitFactionGroup", "GetTaxiMapID", "C_TaxiMap", "Enum", "UnitIsGhost", "C_DeathInfo", "UnitName", "GetMinimapShape", "Minimap", "C_Minimap", "UIParent", "FlightMapFrame", "TaxiFrame", "tinsert", "UISpecialFrames", "debugstack",
  "ScrollingEdit_OnCursorChanged", "ScrollingEdit_OnTextChanged", "ScrollingEdit_OnUpdate", "ScrollingEdit_SetCursorOffsets",
}
files["Data/*.lua"] = { max_line_length = false }
