# Contributing

Contributions are welcome.

## How to contribute

1. Fork the repository and create a branch from `main`.
2. Make one feature or fix per pull request, and follow the existing code style.
3. Run the checks (see below).
4. Open a pull request against `main`. The checks run on it automatically.

## Guidelines

- Write commits as [Conventional Commits](https://www.conventionalcommits.org/): `feat: ...`, `fix: ...`, `docs: ...`. Write the description for players, because it becomes the changelog line, also on the What's new page in the game.
- Don't change `CHANGELOG.md`, `src/Changelog.lua` or version numbers; that happens automatically when a release is made.
- Everything that ships with the addon lives in `src/`. Keep the `.toc` file list in load order.
- To test in game, link `src/` into your AddOns folder as `LuaPad`.

## Code layout

Everything is in `src/`; the load order is in `src/LuaPad.toc`.

| Folder | What is in it |
|---|---|
| `Core/` | Helpers, settings, errors, the console, extensions and slash commands |
| `Look/` | The building blocks of the window: colours, buttons, menus, fields, tooltips |
| `Editor/` | The code editor: colouring, typing, undo, finding, tidying |
| `UI/` | Components: a page says what is on it, `Engine.lua` places it and draws it again after every click. New pages are made with `UI.Page`, see `Screens/Trash.lua` |
| `Rules/` | What a rule is: defaults, checks, the Lua it becomes and reading that back. `Catalog/` lists every choice and its words |
| `Aura/` | What runs a rule: `Triggers/` read the game, `Region/` draws, `Instance/` is one running rule |
| `Snippets/` | Running, saving and sharing snippets, groups, versions and the trash |
| `Window/` | The window itself and `List/`, the list on the right |
| `Screens/` | One file per screen; the `Rule/` and `Lua/` screens have a folder |
| `Media/` | Fonts and pictures |
| `Extras/` | Parts that start later, some with a switch in Settings. Each file gives its code to `LP.Extensions.Add`, and it only runs when the part is on and needed |

A module puts what others use on its own table (`LP.Look`, `LP.Aura`, `LP.List`, ...); the rest stays local to its file.

Rules of thumb:

- A setting is added to `Prefs.LIST` in `src/Core/Prefs.lua`, and to its section in `src/Screens/Settings.lua`.
- Something new to watch needs an entry in `src/Rules/Catalog/Triggers.lua` and the code that reads the game in `src/Aura/Triggers/`.
- Saved snippets of players must keep working: change their form only with a step in `src/Rules/Migrate.lua`.

## Checks

The checks live in [wow-addon-ci](https://github.com/jordinbrouwer/wow-addon-ci). Clone it next to this repository; it needs Python 3 and `luacheck`. From this repository's root:

- `python3 ../wow-addon-ci/scripts/checks/run.py quick`: fast structural checks.
- `python3 ../wow-addon-ci/scripts/checks/run.py`: everything CI runs.

## Releases (maintainers)

A `feat`, `fix` or breaking commit in `src/` on `main` releases automatically: the pipeline writes the changelog and `src/Changelog.lua` (what the game shows), tags the version and publishes it to GitHub and CurseForge. **Actions > Pipeline > Run workflow** on `main` can force a `patch`, `minor` or `major` release.

Descriptions, website and images on GitHub and CurseForge can only be changed on their websites. The pipeline compares them with the code and, when they differ, shows a warning and a summary with what to paste.

Repository setup:

- Secrets `CF_API_TOKEN` and `CF_PROJECT_ID` for the CurseForge upload.
- `github-actions` must be allowed to push to `main` (for the release commit and the README release block).
