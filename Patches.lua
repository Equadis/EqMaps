-- Client map tiles repainted in the Sea folder (the repeated sea names are
-- gone), and extra art over the gap by Orgrimmar.
OpenMapOcto.repainted = {
    Aszhara = {[8] = true, [12] = true},
    Azeroth = {[1] = true, [2] = true, [5] = true, [6] = true},
    Balor = {[4] = true},
    Barrens = {[8] = true, [12] = true},
    BlackstoneIsland = {[8] = true, [12] = true},
    Darkshore = {[1] = true, [2] = true, [5] = true, [6] = true},
    Desolace = {[1] = true, [2] = true},
    Durotar = {[8] = true, [12] = true},
    Dustwallow = {[7] = true, [8] = true, [11] = true, [12] = true},
    Feralas = {[1] = true, [5] = true},
    Gillijim = {[1] = true, [5] = true},
    Gilneas = {[5] = true, [9] = true},
    GrimReaches = {[3] = true, [4] = true},
    Icepoint = {[1] = true},
    Kalimdor = {[7] = true, [8] = true},
    Lapidis = {[5] = true},
    Moonwhisper = {[1] = true, [8] = true, [12] = true},
    Northwind = {[1] = true},
    Silverpine = {[1] = true, [2] = true, [5] = true, [6] = true},
    StonetalonMountains = {[5] = true},
    Stranglethorn = {[6] = true, [7] = true, [10] = true, [11] = true},
    Tanaris = {[4] = true, [8] = true},
    TelAbim = {[4] = true},
    Teldrassil = {[7] = true, [8] = true, [11] = true, [12] = true},
    ThalassianHighlands = {[1] = true},
    Tirisfal = {[3] = true},
    Westfall = {[1] = true, [5] = true},
}
-- {texture, left, top, right, bottom} as fractions of the Orgrimmar map.
OpenMapOcto.patches = {
    {"OrgMountains", -0.0182, -0.2848, 1.3354, 0.8152},
    {"OrgSea", 0.9414, 0.0273, 2.0182, 1.1182},
}
