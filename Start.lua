-- ============================================================
-- MaM — Start (loader for the latest release)
--
-- Update the links below with every release.
-- Run in Xeno: paste this file and execute
-- (or just load the file if your injector supports it).
-- ============================================================

local VERSION = "v1.0"
local URL = "https://raw.githubusercontent.com/Skeltx/Mine-a-Mountain-Script/main/MaM%20v1.0.lua"

print("[MaM] Loading latest version (" .. VERSION .. ") ...")
loadstring(game:HttpGet(URL))()
