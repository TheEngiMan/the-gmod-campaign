
local PLUGIN = PLUGIN

PLUGIN.name = "Ambient Music"
PLUGIN.description = "Adds a system to play and configure ambient music on the client side."
PLUGIN.author = "bruck"
PLUGIN.license = [[
Copyright 2025 bruck
This work is licensed under the Creative Commons Attribution-NonCommercial-ShareAlike 4.0 International License.
To view a copy of this license, visit http://creativecommons.org/licenses/by-nc-sa/4.0/.
]]

ix.util.IncludeDir(PLUGIN.folder .. "/hooks", true)
ix.util.IncludeDir(PLUGIN.folder .. "/meta", true)
ix.util.Include("sh_config.lua")

-- do NOT include the 'sound/' prefix in your file names for the track list
PLUGIN.ambientTracks = {
    "music/willard/passive/passivemusic_01.ogg",
    "music/willard/passive/passivemusic_02.ogg",
    "music/willard/passive/passivemusic_03.ogg",
    "music/willard/passive/passivemusic_04.ogg",
    "music/willard/passive/passivemusic_05.ogg",
    "music/willard/passive/passivemusic_06.ogg",
    "music/willard/passive/passivemusic_07.ogg",
    "music/willard/passive/passivemusic_08.ogg",
    "music/willard/passive/passivemusic_09.ogg",
    "music/willard/passive/passivemusic_10.ogg",
    "music/willard/passive/passivemusic_11.ogg",
    "music/willard/passive/passivemusic_12.ogg",
    "music/willard/passive/passivemusic_13.ogg",
    "music/willard/passive/passivemusic_14.ogg",
    "music/willard/passive/passivemusic_15.ogg",
    "music/willard/passive/passivemusic_16.ogg",
    "music/willard/passive/passivemusic_17.ogg",
    "music/willard/passive/passivemusic_18.ogg",
    "music/willard/passive/passivemusic_19.ogg",
    "music/willard/passive/passivemusic_20.ogg"
}