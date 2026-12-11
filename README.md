# Tasks

Tasks is a widget for the [YASB](https://github.com/amnweb/yasb) 3 status bar on Windows. It puts your
[TickTick](https://ticktick.com) or [Todoist](https://todoist.com) tasks on the bar, so you can see what's due and tick
things off without opening the app.

The bar shows a checklist with a badge for what's overdue or due today. Its popup lists your overdue, today's, upcoming
and undated tasks to tick off, under a field for jotting new ones. Todoist support follows Todoist's API documentation
and hasn't yet been tested against a live account.

## Requirements

- YASB 3.0 or later, on Windows 10 or 11.
- A TickTick or Todoist account, and its personal API token.
- Optional: the TickTick or Todoist desktop app, for the right click.
- Optional: [Prefs](https://github.com/avodahrwx/yasb-addons-prefs), to change the settings from a panel.

## Install

Install the widget from its GitHub repository:

```powershell
yasbc addons install https://github.com/avodahrwx/yasb-addons-tasks
```

YASB asks you to confirm, since YASB's developers haven't reviewed addons installed from a link. Then list `avodahrwx.tasks` under a slot of a bar in `config.yaml`:

```yaml
bars:
  yasb-bar:
    widgets:
      right:
        - avodahrwx.tasks
        - Clock
```

## Add your token

Tasks talks to your service with a personal API token. The first time you open its popup, it asks for the token:
paste it and press Enter.

- **TickTick:** in the TickTick web app, click your avatar, then **Settings**, **Account**, **API Token**.
- **Todoist:** in Todoist, go to **Settings**, **Integrations**, **Developer**, and copy the API token. Choose Todoist
  in Prefs first, or the popup asks for a TickTick token. Todoist subtasks show as ordinary tasks.

To use another token later, click the key button at the top of the popup. If the service turns your token down, the
popup asks for a new one.

## Use

- **Left click** opens the popup, with the cursor in the field at the top. Type a task and press Enter to add it.
- **Tick a task** to complete it. A repeating task comes back at its next date.
- **Right click** opens the TickTick or Todoist desktop app, or its website when the app isn't installed in its usual
  folder (`C:\Program Files (x86)\TickTick` or `%LOCALAPPDATA%\Programs\todoist`). Installing the app takes
  effect after YASB restarts.

New tasks have no date by default and go to the chosen project, or your Inbox. The **No date** section lists the
undated tasks in that project, or in the Inbox when all projects are shown, so jotted tasks wait there to be sorted.

The badge counts what's overdue or due today, in red when anything is overdue. When the token is missing or the
service can't be reached, the checklist turns into a red warning sign; the tooltip and the popup say why.

## Change the options

With [Prefs](https://github.com/avodahrwx/yasb-addons-prefs) on your bar, its panel has a Tasks section with every
setting: the service, one project or all of them, how many days ahead Upcoming reaches, the No date section, whether
new tasks are due today, what a right click opens, how often it refreshes with the popup open and in the background,
the badge's style, and whether to hide the button when nothing is due. Prefs keeps your choices in its own data
folder, so updates never touch them, and Tasks uses them on a bar without Prefs too. Colours and fonts come from your
theme.

## How it works

Tasks sends requests only to the service you choose, `api.ticktick.com` or `api.todoist.com`, with your token.

It keeps your token in `tokens.json` in its data folder, `%LOCALAPPDATA%\YASB\data\avodahrwx.tasks`, as plain text, the
way YASB's own GitHub widget keeps its token. The last list it read is in `cache.json` beside it, so the badge shows as
soon as YASB starts. YASB's log gets a line when a request fails, with the service, method, path and status, never your
token or your tasks.

`node --test ".tests/*.test.js"` runs the tests. The design and plan are in `.github/docs`.

## More for YASB

- [YASB](https://github.com/amnweb/yasb): the status bar for Windows that these addons run on.
- [yasb-addons](https://github.com/amnweb/yasb-addons): the official collection of YASB addons.

### My other YASB projects

- [Catelier](https://github.com/avodahrwx/catelier): a Catppuccin bar for YASB 3, with its Purrlescence theme, Taboret
  layout and widgets for komorebi and GlazeWM. It comes with Prefs, Displays, Drives and Tasks.
- [Prefs](https://github.com/avodahrwx/yasb-addons-prefs): one settings panel for your theme, layout and widgets, kept
  in a file that updates never touch.
- [Displays](https://github.com/avodahrwx/yasb-addons-displays): switch between Extended, Mirrored and one monitor
  alone, and set each monitor's brightness and contrast.
- [Drives](https://github.com/avodahrwx/yasb-addons-drives): how full your drives are and how healthy each disk is.
- [yasb-uxlint](https://github.com/avodahrwx/yasb-uxlint): renders an addon in other themes, in light and dark mode, on
  every bar edge and at every display scale, and flags what its users would run into, such as faint text or a popup off
  the screen.

My other projects are on [my GitHub profile](https://github.com/avodahrwx).

## License

MIT
