# Changelog

All notable changes to ClassicUI Forever: Standalone Action Bars are documented here. It has version numbers of its own, apart from the full ClassicUI Forever's.

## [1.6.0] - 2027-01-02

### Added
- Simplified and Traditional Chinese.

## [1.5.0] - 2026-12-29

### Added
- XP bar text always shown, a new option (off by default): turn it on in the options to keep the XP and reputation bars' numbers on the bars.

### Changed
- The classic XP bar's text reads as in Classic, for example (60%) 99341 / 167100.

### Fixed
- On Retail, the classic bar can no longer stay over the pet battle interface during a pet battle.
- In battlegrounds the honor bar stays off the classic bar while it has no progress, so it can no longer show and disappear.

## [1.4.1] - 2026-12-25

### Fixed
- BetterBlizzFrames' action bar font can no longer be lost when you log in.
- In gamepad mode, picking a choice from one of the addon's drop-down menus can no longer cause a blocked action error.

## [1.4.0] - 2026-12-22

### Added
- Faded action bars can be linked: check Linked to other faded bars under a bar's Faded Opacity in Edit Mode, and the mouse on any linked bar brings all of them back.
- The micro menu fades like the action bars, with Faded Opacity and Show Only On Hover in its Edit Mode box.
- The key ring's Edit Mode box has a Show drop down: Shown, With the bags, or Hidden.

### Changed
- The micro menu, bags, key ring, and latency bar keep their place for each Edit Mode layout.
- Hiding the gryphons, the key ring, the latency bar, or a piece's bar art is done in that piece's Edit Mode box, for each layout.
- The stance, pet and possess bars sit where Era puts them on the classic bar.
- The XP bar and the reputation bar over it stand at Era's height.

### Fixed
- Action bars you moved in Edit Mode stay put when a fight ends or the interface is hidden and shown in a fight.
- The stance, pet, and totem bars can no longer land on top of a moved Action Bar 2.
- Turning off bar 2 or bar 3 leaves the other where it was.
- An action bar addon that takes over the game's bars keeps its buttons and their look.
- With Always Show Buttons off, a bar's empty slots show again for a spell or item you pick up.
- Macro names on the action buttons are drawn at Classic Era's size.
- The Group Finder micro button's background matches the other micro buttons.
- Dragging the micro menu's Size slider in Edit Mode no longer makes a menu you moved jump around.
- On Retail, the classic bars step aside for the game's vehicle bar.

## [1.3.0] - 2026-11-05

### Added
- Fade any action bar: select it in Edit Mode, and under the game's own settings for it set its Faded Opacity, or check Show Only On Hover. A faded bar comes back to full while the mouse is on it or a spell is dragged to it; the stone band and gryphons stay.

### Fixed
- With the game's own nameplates up and another addon drawing nameplate auras, new nameplates appearing no longer throw a Lua error from the theme (#237).

## [1.2.0] - 2026-11-04

### Added
- Action bars follow Edit Mode's Icon Padding: raise it on a bar to spread its buttons apart. On Action Bar 1 the stone band widens with it, each button still on its socket.

## [1.1.3] - 2026-11-04

### Changed
- Kept in step with ClassicUI Forever 0.42.0.

## [1.1.2] - 2026-11-04

### Changed
- On Forever, a chat line at login thanks you for playing on the new client and links the page to report bugs, so they get fixed as soon as possible.

## [1.1.1] - 2026-11-03

### Changed
- The interface size questions and check boxes name the game's UI Scale and the percent they set, in fewer words. The classic layout's size question also says what your UI Scale is now.

## [1.1.0] - 2026-10-30

### Changed
- With Bag bar on backpack only, a click on the backpack shows the other bags or folds them away again, in place of the small arrow beside it. It is Ctrl-click by default; Show bags with picks Alt, Shift or a right-click instead.
- Hide key ring art also clears the key ring's own slot on the classic bar, not only its art when the key ring is moved off the bar. It takes over from the Hide key ring art too box under Hide bags bar art, which is gone; where that box was checked, Hide key ring art is checked for you.
- With Classic bar off, a Bag bar pick the game's own bag bar cannot follow is grayed, and its tooltip says why: the whole pick on Forever, where the game's bar keeps a socket for every bag, and Backpack only on retail, where the game's bar folds with its own arrow.

## [1.0.0] - 2026-10-29

### Changed
- Version numbers of its own from now on, starting at 1.0.0. Earlier files carried the full addon's numbers (0.40.3 and 0.40.5).
- The settings window has a search box.

### Fixed
- The welcome note (right-click the minimap button) is about this addon; it described the full addon's professions button and reagent bag.
