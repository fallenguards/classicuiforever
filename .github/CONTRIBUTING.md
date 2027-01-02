# Contributing to ClassicUI Forever

Thanks for helping out. These notes keep pull requests quick to review and easy to land.

## Before you start

- A bug fix is welcome as a pull request right away. Link its issue if there is one.
- A new feature or a larger rework needs an issue first, and the maintainer's go-ahead on that issue before you build it: the "help wanted" label. A pull request that adds a feature without one is closed.
- The addon restores the 1.x look of the stock UI, and that is its whole scope. Out of scope and declined: features taken from other addons, switches that only turn off default game behavior, and styling options such as font, text size, outline or background pickers.

## Pull requests

- One change per pull request. A rework of existing code goes in its own pull request, ahead of the feature that needs it.
- Follow `tools/CONVENTIONS.md`, and run `bash tools/ci-local.sh` before opening the pull request: it should end with "all steps passed".
- Test in game on WoW Forever, in and out of combat, and say which class and level you used.
- Leave `CHANGELOG.md`, the What's New texts and the version number alone, and don't add changelog or notes files of your own. They are written at release, from your description.
- Keep the description short: what changed, why, and how you tested it. A few lines and a screenshot usually cover it.
- Keep the template's headings and tick its checklist. A check on the pull request reads both, and it refuses a new option with no linked issue that has the go-ahead.

## AI tools

You may use them, but you are responsible for everything you submit. Read and trim generated code and text before you open the pull request, and mention in the description that you used them.

## Code and license

Only submit code you wrote yourself; don't copy code from other addons. The addon is source-available, not open source: by submitting a contribution you grant the license described in `LICENSE`.
