# LuaPad

Build your own alerts, timers and bars by clicking them together, or write your own Lua in game.

<!-- release:start -->
[![CurseForge](https://img.shields.io/curseforge/v/1798448?label=CurseForge)](https://www.curseforge.com/wow/addons/lua-pad) [![Downloads](https://img.shields.io/curseforge/dt/1798448?label=downloads)](https://www.curseforge.com/wow/addons/lua-pad) [![GitHub release](https://img.shields.io/github/v/release/jordinbrouwer/LuaPad?label=GitHub)](https://github.com/jordinbrouwer/LuaPad/releases/latest)
<!-- release:end -->

<p><img src="docs/images/1-overview.png" alt="The LuaPad window with a snippet open next to the list, and the bar, icons and warning it makes on the screen above" width="640"></p>

- **No code needed**: a bar for your dots, a reminder for a missing buff, a glow when you can interrupt. You click it together and see it on your screen right away.
- **Or write Lua**: an editor in the game, with colours, a console and the exact line when something goes wrong.
- **Import** a snippet someone shared with you.

## Usage

Type `/lp` to open or close LuaPad, or set a key for it in the game's key bindings. It opens as a small list of your snippets.

<p><img src="docs/images/2-list.png" alt="The list: snippets in the groups Priest and Alerts, and two without a group" width="231"></p>

- Click a snippet to change it. `Done` saves your changes and goes back to the list; `Ctrl + S` saves and stays.
- The switch at the top enables or disables a snippet. Enabled snippets start again after you log in and after `/reload`.
- Groups keep the list tidy. Click the arrow or the name of a group to fold it, click the rest of its row to open it, and use its switch to enable or disable the whole group.
- Right-click a snippet or a group for more, like a copy, sharing or the trash.
- A deleted snippet stays in the trash for 7 days. You can change that in `Settings` > `Snippets`.

### Commands

- `/lp` or `/luapad`: open or close LuaPad.
- `/lp <name>`: open the snippet with that name; a part of the name is enough.
- `/lp new`: make a new snippet.
- `/lp import`: import a snippet.
- `/lp settings`: open the settings.
- `/lp trash`: open the trash.
- `/lp events`: see live which events the game fires.
- `/lp pick`: click on your screen to get the name of what is there.
- `/lp where`: show the name and number of the map you are on, in chat.

### Keys

`Ctrl + /` shows every key. The ones you will use most:

| Key | What it does |
|---|---|
| `Ctrl + K` | Search your snippets, the settings and everything LuaPad can do |
| `Ctrl + S` | Save |
| `Ctrl + Z` / `Ctrl + Y` | Undo / redo |
| `Ctrl + D` | Duplicate |
| `Ctrl + Tab` | Go to the previous snippet |
| `Ctrl + F` / `Ctrl + Shift + F` | Find in your code / in all snippets |
| `Esc` | Close a menu, go back a step, close LuaPad |

## Snippets without code

### Make a new one

Click `+ New` and pick what you want to make.

<p><img src="docs/images/3-new.gif" alt="Making a new one: New, Follow a buff, the name Renew, and the icon is on the screen" width="640"></p>

### The steps

A snippet reads like a sentence. Click a line to change it, and `+ Add` for a step that is not there yet.

<p><img src="docs/images/4-when.png" alt="The When step: the debuff Shadow Word: Pain, on my target, cast by me" width="640"></p>

| Step | What it does |
|---|---|
| `When` | What to watch: buffs and debuffs, cooldowns, casts, health and power, combat, your gear and bags, where you are and more |
| `Show` | An icon, a bar, a text or a picture, or nothing on your screen |
| `Change` | Looks different when something is true, like a red bar for the last 5 seconds |
| `Also do` | A sound, a text, a glow, a chat message or your own Lua, when it shows or goes away |
| `Only when` | Where and for whom it works: in combat, your spec, your group, a zone, your gear |

<p><img src="docs/images/5-change.gif" alt="A bar turns red and glows under 5 seconds left, and the Change step that does it opens" width="640"></p>

### Make it yours

`More options` in a step has everything about it: colours, texts, borders, glows, animations and position. The search box finds the one you need.

<p><img src="docs/images/6-options.png" alt="More options of a bar: its parts on the left, and the style, direction and colours of the bar next to them" width="640"></p>

### Put it in its place

- Drag what you see to where you want it, or click it and use the arrow keys. `Shift` + arrow keys moves it faster.
- Pull its corner to make it bigger or smaller.
- `Play` shows what the snippet does.
- The eyes in the list show your other snippets next to it.

<p><img src="docs/images/7-place.gif" alt="Dragging a bar to another place, and pulling its corner to make it bigger" width="640"></p>

## Snippets with your own code

<p><img src="docs/images/9-code.gif" alt="Typing two lines of Lua and running them once, with the result in the console" width="640"></p>

`Run once` tries your code without enabling the snippet. When you save or disable a snippet, LuaPad cleans up its events, timers, frames and hooks.

These helpers work in every snippet:

| Helper | What it does |
|---|---|
| `On("EVENT", function(event, ...) end)` | Does something when the game fires an event |
| `Every(seconds, fn)` | Does it again and again |
| `After(seconds, fn)` | Does it once, a bit later |
| `Print(...)` | Writes to your chat and to the console; only you see it |
| `Text(message, color, size, seconds)` | Shows a big text on your screen |
| `Sound(soundKitID)` | Plays a sound of the game |
| `Flash(color, seconds)` | Flashes the edges of your screen |
| `Glow(spellID, seconds)` | Makes the action buttons with this spell glow |
| `Speak(text)` | Reads the text out loud |
| `Chat(text, channel)` | Says it in a chat channel |
| `Option(name, default, min, max)` | A value you can change without touching the code |
| `Watch(label, value)` | Shows a value that changes while the code runs |
| `Store.key = value` | Is kept, also after `/reload` |
| `Bind("CTRL-F1", fn)` | Does something when you press a key |
| `Require("Other snippet")` | Uses the code of another snippet |

A new snippet starts with this list as comments.

### When something goes wrong

<p><img src="docs/images/10-errors.png" alt="A snippet with an error: line 3 is marked and the message is under the code" width="640"></p>

- The line is marked and the message is under your code. `Copy error` copies it.
- When that snippet is not open, a message on your screen names the snippet and the line. Click it to go there.
- A snippet that gives more than 50 errors in one second is disabled.
- Does a snippet get in your way? Hold `Shift` while the game loads, and none of them start.

You can change all of this in `Settings` > `Safety and startup`.

## Sharing

- `Export` gives you a text to copy, for one snippet, a group or everything. Paste it under `+ New` > `Import` to add it.
- `Share` puts a link in chat, or sends the snippet to your group, raid or guild.
- What you add is enabled right away, also Lua code. Only add code from people you trust, or use `Look first` to read it. With `Enable new snippets` set to `Off`, it waits until you enable it.

## Settings

The button at the top right opens the settings, with a search box. By default you see the options you need most; `Options shown` > `All` shows the rest. `Theme` gives LuaPad other colours. At the bottom of the menu on the left you see which version you have; click it to read what is new.

Some parts have a switch. A part that is off does not run, and you don't see it anywhere.

| Part | What it adds | Where in the settings | By default |
|---|---|---|---|
| `Screen effects` | Text on screen, flashes, sounds and glows on action buttons | `Looks and sounds` | On |
| `Speech` | Reads your text out loud | `Looks and sounds` | On |
| `Code help` | Suggestions and warnings while you type code | `Code` | Off |
| `Speed check` | Shows which snippets slow your game down | `Safety and startup` | Off |
| `Minimap button` | A button on the minimap. You choose what each click does | `Interface` | Off |

## In combat

- The LuaPad window closes when a fight starts, and opens again when it is over. Your snippets keep running.
- The game hides some information from addons in combat, such as health, buffs and cooldowns. Buffs on you and your debuffs on enemies can keep working, because the game itself draws them. Other snippets do what the game still allows, or hide until the fight is over.

## Development

Please see [CONTRIBUTING](CONTRIBUTING.md) for development checks and contribution guidance.

## Feedback

Please remember that I'm always working to improve the addon, so I'm interested in hearing directly from you about anything you want to share or ask. You can report this using the issues on GitHub.
When reporting bugs or unexpected behavior, include your addon version and the text of `Export` for the snippet it is about.

## Changelog

Please see the [CHANGELOG](CHANGELOG.md) for more information about recent changes.

## License

This project is open-sourced software licensed under the [MIT license](https://opensource.org/licenses/MIT).

## Support me

If you find my work valuable or just want to show your appreciation, you can buy me a coffee!

[!["Buy Me A Coffee"](https://www.buymeacoffee.com/assets/img/custom_images/orange_img.png)](https://buymeacoffee.com/jordinbrouwer)
