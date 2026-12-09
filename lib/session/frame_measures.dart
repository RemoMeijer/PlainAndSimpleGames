// The game frame's measurements (docs/look.md §8.1) that a game's pure layout function needs
// too, in points. Plain constants without Flutter, so such a function can import them.

/// The height an upright board keeps free at its bottom for the game's chips, which sit 30 pt
/// from it.
const double frameBottomReserve = 86;

/// Sideways: the narrowest rail, room for a square 44 pt chip with its edge strip and shadow.
const double frameMinRail = 68;

/// Sideways: how far chips and the title keep from a rail's edges and from each other, room
/// for an edge strip and a shadow.
const double frameRailPad = 12;
