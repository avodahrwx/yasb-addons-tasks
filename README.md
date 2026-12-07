# Tasks for YASB

A [YASB](https://github.com/amnweb/yasb) 3 widget for your todo list. The bar shows a checklist with a badge for
what's overdue or due today. Its popup lists your overdue, today's, upcoming and undated tasks to tick off, under a
field for jotting new ones. It works with [TickTick](https://ticktick.com) and [Todoist](https://todoist.com).
Todoist support follows Todoist's API documentation and hasn't yet been tested against a live account.

## Install

```
yasbc addons install avodahrwx.tasks
```

Then add `avodahrwx.tasks` to a bar in `config.yaml`.

## Add your token

Tasks talks to your service with a personal API token, kept in YASB's `.env` file in your config folder
(`%USERPROFILE%\.config\yasb\.env`). Tasks never writes it anywhere else.

- **TickTick:** in the TickTick web app, click your avatar, then **Settings**, **Account**, **API Token**. Add the
  line `TICKTICK_TOKEN=your-token`.
- **Todoist:** in Todoist, go to **Settings**, **Integrations**, **Developer**, and copy the API token. Add the line
  `TODOIST_TOKEN=your-token`, and choose Todoist in the settings. Todoist subtasks show as ordinary tasks.

Exit and start YASB again after editing `.env`. A reload keeps the token YASB already had.

## Using it

- **Left click** opens the popup, with the cursor in the field at the top. Type a task and press Enter to add it.
- **Tick a task** to complete it. A repeating task comes back at its next date.
- **Right click** opens the TickTick or Todoist desktop app, or its website when the app isn't installed in its usual
  folder (`C:\Program Files (x86)\TickTick` or `%LOCALAPPDATA%\Programs\todoist`). Installing the app takes
  effect after YASB restarts.

New tasks have no date by default and go to the chosen project, or your Inbox. The **No date** section lists the
undated tasks in that project, or in the Inbox when all projects are shown, so jotted tasks wait there to be sorted.

The badge counts what's overdue or due today, in red when anything is overdue. When the token is missing or the
service can't be reached, the checklist turns into a red warning sign; the tooltip and the popup say why.

## Settings

With [Prefs](https://github.com/avodahrwx/yasb-addons-prefs) on your bar, the Tasks section of its panel has the
settings most people change. Without it, make a widget of your own that wraps Tasks and sets them, such as
`widgets\MyTasks\MyTasks.qml`, and put `MyTasks` in `config.yaml` in its place:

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

## What it reads and sends

Tasks sends requests only to the service you choose, `api.ticktick.com` or `api.todoist.com`, with your token. It
keeps the last list it read in `%LOCALAPPDATA%\YASB\avodahrwx.tasks.cache.json`, so the badge shows as soon as YASB
starts. YASB's log gets a line when a request fails, with the service, method, path and status, never your token
or your tasks.

## Development

`node --test ".tests/*.test.js"` runs the tests. The design and plan are in `.github/docs`.

## License

MIT
