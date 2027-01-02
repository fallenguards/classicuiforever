# Changelog

All notable changes to ClassicUI Forever: Standalone Nameplates are documented here. It has version numbers of its own, apart from the full ClassicUI Forever's.

## [1.3.0] - 2027-01-02

### Added
- Simplified and Traditional Chinese.

## [1.2.1] - 2026-12-31

### Fixed
- Turn on Text shadow in the options, and nameplates that come into view can no longer be missing it.

## [1.2.0] - 2026-12-30

### Added
- Text shadow, a new option (off by default): with Classic fonts on, turn it on in the options to put a shadow under names and levels.

### Changed
- "Cast bar: icon beside it" is now called "Cast bar icon outside the bar", and is listed only while "Spell Icon" is on in the game's own nameplate options.

### Fixed
- With the spell's icon outside a nameplate's cast bar, the icon can no longer give way to the shield on a cast that cannot be interrupted. The shield stands beside it.

## [1.1.1] - 2026-12-25

### Fixed
- In gamepad mode, picking a choice from one of the addon's drop-down menus can no longer cause a blocked action error.

## [1.1.0] - 2026-12-22

### Added
- Classic in the game's nameplate Style list (Options, Nameplates). Picking another style there turns the classic plates off, and Classic turns them back on.
- "Cast bar", on by default. Unchecked, the nameplates' cast bars are left to the game and to other nameplate addons.
- Class colors can be for friendly players only, or enemies only.

### Changed
- Same size near and far changes the game's own nameplate settings and is kept per character.

### Fixed
- Enemy players' nameplates show their class color in battlegrounds and dungeons, where they were red.
- The glow on a nameplate's cast bar for a cast aimed at you can no longer reach past the bar's border.
- With another addon drawing nameplate auras, new nameplates appearing no longer throw a Lua error from the theme.

## [1.0.4] - 2026-11-04

### Changed
- Kept in step with ClassicUI Forever 0.42.0.

## [1.0.3] - 2026-11-04

### Changed
- On Forever, a chat line at login thanks you for playing on the new client and links the page to report bugs, so they get fixed as soon as possible.

## [1.0.2] - 2026-11-03

### Changed
- The size box in Default toggles' confirm names the game's UI Scale and the percent it sets.

## [1.0.1] - 2026-10-30

### Changed
- Changing target or focus lays out only the two nameplates involved, not every plate on screen.
- The addon's own nameplate art (borders, cast bar frames, the glow) is drawn once per plate, not again on every update and every cast.
- Player nameplates check whether their color needs to change once a second instead of five times, which counts most in cities and battlegrounds.
- A buff or debuff change on one nameplate updates the rings around that plate's aura icons only, not those on every plate.

## [1.0.0] - 2026-10-29

### Changed
- Version numbers of its own from now on, starting at 1.0.0. Earlier files carried the full addon's numbers (0.40.5).
- The settings window has a search box.

### Fixed
- The welcome note (right-click the minimap button) is about this addon; it described the full addon's action bars and bags.
