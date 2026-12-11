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

Tasks talks to your service with a personal API token, kept in YASB's `.env` file in your config folder
(`%USERPROFILE%\.config\yasb\.env`). Tasks never writes it anywhere else.

- **TickTick:** in the TickTick web app, click your avatar, then **Settings**, **Account**, **API Token**. Add the
  line `TICKTICK_TOKEN=your-token`.
- **Todoist:** in Todoist, go to **Settings**, **Integrations**, **Developer**, and copy the API token. Add the line
  `TODOIST_TOKEN=your-token`, and choose Todoist in the settings. Todoist subtasks show as ordinary tasks.

Exit and start YASB again after editing `.env`. A reload keeps the token YASB already had.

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

With [Prefs](https://github.com/avodahrwx/yasb-addons-prefs) on your bar, the Tasks section of its panel has the
settings most people change. Without it, the options are in the `Settings` block at the top of `Tasks.qml`. An update
replaces that file, so keep your changes in a widget of your own that wraps it. Save this as
`widgets\MyTasks\MyTasks.qml` in your config folder and list `MyTasks` in `config.yaml` in place of
`avodahrwx.tasks`:

```qml
import "../avodahrwx.tasks" as Addon

Addon.Tasks {
    settings {
        service: "todoist"
        daysAhead: 3
    }
}
```

| Setting | Default | What it does |
| --- | --- | --- |
| `service` | `"ticktick"` | `"ticktick"` or `"todoist"` |
| `projectId` | `""` | One project's id, or `""` for all projects |
| `daysAhead` | `7` | How many days ahead Upcoming reaches, 1 to 30 |
| `showUndated` | `true` | The No date section |
| `quickAddDue` | `"none"` | `"none"` adds tasks with no date; `"today"` makes them due today |
| `openIn` | `"app"` | What a right click opens: `"app"` or `"web"` |
| `popupRefresh` | `60` | Seconds between refreshes while the popup is open, 15 to 600 |
| `backgroundRefresh` | `true` | Refresh while the popup is closed |
| `backgroundInterval` | `10` | Minutes between those refreshes, 1 to 120 |
| `hideWhenEmpty` | `false` | Hide the button when nothing is due; it stays visible when there's a problem |
| `badgeStyle` | `"count"` | `"count"` or `"dot"` |

Colours and fonts come from your theme, and each has a setting of its own in `Tasks.qml`.

## How it works

Tasks sends requests only to the service you choose, `api.ticktick.com` or `api.todoist.com`, with your token.
`serviceAddress` in `Tasks.qml` replaces that address; it's there so tests can point Tasks at a fake service, so leave
it empty.

It keeps the last list it read in `cache.json` in its data folder, `%LOCALAPPDATA%\YASB\data\avodahrwx.tasks`, so
the badge shows as soon as YASB starts. YASB's log gets a line when a request fails, with the service, method, path and
status, never your token or your tasks.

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
