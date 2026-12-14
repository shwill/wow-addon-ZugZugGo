std = "lua51"
max_line_length = 160
files["Locale.lua"] = { max_line_length = false }
self = false
ignore = { "212/_", "212/self", "213", "211/ADDON" }
globals = { "ZugZugGoGraphs", "ZugZugGoTransit", "ZugZugGoDrops", "ZugZugGoLevels", "ZugZugGoDungeons", "ZugZugGoFlights", "ZugZugGoDB", "ZugZugGoCharDB", "SLASH_ZUGZUGGO1", "SLASH_ZUGZUGGO2", "SLASH_ZUGZUGGO3", "SlashCmdList", "ZugZugGo", "TomTom", "SLASH_ZUGZUGGO_WAY1" }
read_globals = {
  "CreateFrame", "C_Timer", "C_Map", "CreateVector2D", "CreateFromMixins", "MapCanvasDataProviderMixin", "WorldMapFrame",
  "GetUnitSpeed", "IsMounted", "GetLocale", "GetFramerate", "GetTime", "issecretvalue", "format", "print", "unpack", "time",
  "debugprofilestop", "geterrorhandler", "IsSwimming", "C_Navigation", "C_SuperTrack", "UiMapPoint", "WorldFrame", "GetCameraZoom", "IsInInstance", "IsControlKeyDown", "IsMetaKeyDown", "GameTooltip", "C_AddOns", "GetPlayerFacing", "GetCVar", "GetServerTime", "GetUnitSpeed", "PlaySound", "SOUNDKIT", "UIErrorsFrame", "UnitOnTaxi", "UnitAffectingCombat", "UnitPosition", "C_Texture", "GetBindingKey", "UnitLevel", "UnitFactionGroup", "C_QuestLog", "GetTaxiMapID", "C_TaxiMap", "Enum", "UnitIsGhost", "C_DeathInfo", "UnitName", "GetMinimapShape", "Minimap", "C_Minimap", "UIParent", "FlightMapFrame", "TaxiFrame", "tinsert", "UISpecialFrames", "debugstack", "STANDARD_TEXT_FONT", "date", "UnitIsDeadOrGhost",
  "Settings", "MinimalSliderWithSteppersMixin", "GetMouseFoci", "GetCursorPosition", "OpenMapAPI",
  "ScrollingEdit_OnCursorChanged", "ScrollingEdit_OnTextChanged", "ScrollingEdit_OnUpdate", "ScrollingEdit_SetCursorOffsets",
}
files["Data/*.lua"] = { max_line_length = false }
