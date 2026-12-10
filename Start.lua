-- ============================================================
-- MaM — Start (loader for the latest release)
--
-- Update the links below with every release.
-- Run in Xeno: paste this file and execute
-- (or just load the file if your injector supports it).
-- ============================================================

local VERSION = "v0.8"
local URL = "https://raw.githubusercontent.com/Skeltx/Mine-a-Mountain-Script/main/MaM%20v0.8.lua"

print("[MaM] Loading latest version (" .. VERSION .. ") ...")
loadstring(game:HttpGet(URL))()
