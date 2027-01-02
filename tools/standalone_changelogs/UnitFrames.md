# Changelog

All notable changes to ClassicUI Forever: Standalone Cast Bars and Unit Frames are documented here. It has version numbers of its own, apart from the full ClassicUI Forever's.

## [1.4.0] - 2027-01-02

### Added
- Hide last names on, a new list under Unit frames in the options (every frame off by default): turn on the party, target or focus frame to show only first names there.
- Simplified and Traditional Chinese.

## [1.3.1] - 2026-12-31

### Changed
- The search box in the Cooldown Manager's settings window has the classic border.

## [1.3.0] - 2026-12-29

### Added
- The Cooldown Manager wears the classic look: icons in the classic slot border, tracked bars like cast bars. To get the game's own back, uncheck Cooldown manager in the options, under Unit frames.

## [1.2.1] - 2026-12-25

### Fixed
- In gamepad mode, picking a choice from one of the addon's drop-down menus can no longer cause a blocked action error.

## [1.2.0] - 2026-12-22

### Added
- Class colored names and health can be for friendly players only, or enemies only.
- Raid panel on hover: the group panel at the left edge of the screen stays hidden until you move the mouse over it. Off by default.
- Raid panel edge when closed keeps the closed panel's frame along the screen's edge, as Era's does. Off by default.
- Unit frame tooltips leave off the game's "Right click for Frame Settings" line. Turn off Hide right-click hint to see it again.

### Changed
- The raid and party panel at the screen's left edge has the classic look and order.

### Fixed
- The raid and party panel no longer causes an error or loses its rows when your group changes during a fight.
- The party buff window no longer stays up after leaving a group in a fight.
- The disconnected icon on a party member sits on their portrait, and a role icon no longer stretches across the frame.
- The pet frame's health and focus bars fill their slots.
- The line across the foot of the target and focus frames is gone.
- The threat percent over the target and focus stops at 999%, as Classic Era's did.

## [1.1.4] - 2026-11-05

### Fixed
- With the game's own nameplates up and another addon drawing nameplate auras, new nameplates appearing no longer throw a Lua error from the theme (#237).

## [1.1.3] - 2026-11-04

### Fixed
- With Status Text on, the target and focus frames' health number on the right stays on the health bar; on Forever's launch build it stood past the portrait.

## [1.1.2] - 2026-11-04

### Changed
- On Forever, a chat line at login thanks you for playing on the new client and links the page to report bugs, so they get fixed as soon as possible.

## [1.1.1] - 2026-11-03

### Changed
- The size box in Default toggles' confirm names the game's UI Scale and the percent it sets.

## [1.1.0] - 2026-11-02

### Added
- Boss frames in the classic art: the boss frames of a dungeon or raid fight wear the old dragon frame, with the level in its round ring, the raid mark at the end of the bars and the threat percent over the name. Their cast bars sit clear of the art, beside the frame or under it as Edit Mode's Cast Bar on Side picks. On for everyone; uncheck Boss in the Frames list to get the game's own back.

## [1.0.1] - 2026-10-30

### Changed
- In a fight, the target and focus frames no longer put their aura rows back in place on every threat change.

## [1.0.0] - 2026-10-29

### Added
- First release: the 1.x player, target, focus, pet and party frames, cast bars and combo points from ClassicUI Forever, as an addon of their own.
