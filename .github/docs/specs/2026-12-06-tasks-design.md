# Tasks: a YASB 3 addon for your todo list, with TickTick and Todoist backends

Date: 2026-12-06. Status: designed, not built. Addon id `avodahrwx.tasks`, repository
`avodahrwx/yasb-addons-tasks` (local first, public on GitHub when the user says so).

## Why

Checking what's due means switching to the todo app, and so does jotting down a task while working on something
else. Tasks puts a count of what's due on the bar, and a popup that lists overdue, today's, upcoming and undated
tasks, ticks them off and adds new ones, without leaving the desktop. It's a
shareable addon, so the service sits behind an adapter: TickTick and Todoist first, with room for Things 3.

## Scope

First version:

- A bar icon with a badge: the number of tasks overdue or due today.
- A popup with quick-add at the top and the tasks grouped as Overdue, Today, Upcoming and No date.
- Ticking a task completes it. Quick-add jots a task with no date, to be sorted later, or one due today if
  `quickAddDue` says so.
- One project, or all of them, chosen in the settings.
- Two backends: TickTick and Todoist.

Later, each only if it fits simply: a Things 3 backend, natural-language quick-add, editing a task's date or priority.

Not covered: subtasks, tags, comments, editing anything but completion. The service's own app does those.

## Feasibility

Checked on 2026-12-06:

- **TickTick** has an Open API at `https://api.ticktick.com/open/v1`. A user creates a personal token in the TickTick
  web app under Settings > Account > API Token, and sends it as `Authorization: Bearer`. TickTick's own CLI
  (`@ticktick/ticktick-cli`) is a thin client of the same API, and its source shows the endpoints Tasks needs:
  `GET /project`, `POST /task/filter`, `POST /task`, `POST /project/{projectId}/task/{taskId}/complete`.
- **Todoist** has an API at `https://api.todoist.com/api/v1`. A user copies a personal token from Settings >
  Integrations > Developer, sent as `Authorization: Bearer`. Endpoints: `GET /tasks` (with `project_id`),
  `GET /tasks/filter?query=`, `POST /tasks`, `POST /tasks/{id}/close`, `GET /projects`. Lists are paged with `cursor`.
  Closing a recurring task moves it to its next date.
- **Things 3** has no public API. `things3-cloud` (github.com/evanpurkhiser/things3-cloud) signs in with the user's
  email and password to Things Cloud's unofficial sync API. There's no Windows build. Tasks doesn't support it in the
  first version, but the backend contract is chosen so a Things backend, which needs state of its own for the sync
  protocol, fits later.
- **YASB 3** gives QML `XMLHttpRequest` for HTTP, `Environment` for reading `.env`, and `FileStore` for the cache. No
  program needs installing.
- No prior work: yasb-addons has no todo widget.

## The mouse button convention

As in Catelier's other widgets: left click opens the popup, and Enter and Space do the same. Right click opens the
service: its desktop app or its web app, as `openIn` says; the tooltip says which. No middle click or wheel action.

The desktop app is started from its file with `Qt.openUrlExternally` (`%ProgramFiles(x86)%\TickTick\TickTick.exe`,
`%LOCALAPPDATA%\Programs\todoist\Todoist.exe`), not through a link scheme: the `ticktick://` link only reaches a
running TickTick, which ignores it. `TasksState.appFile` checks that the file exists. When it doesn't, or the call
returns false, Tasks opens the web app instead.

## Files

The addon folder, installed into `widgets\avodahrwx.tasks\`:

| File | Job |
| --- | --- |
| `Tasks.qml` | The widget: bar icon, badge, tooltip, clicks, `component Settings`, Prefs contract. |
| `TasksPopup.qml` | The popup: header, quick-add, the grouped list, the error line. |
| `TaskRow.qml` | One task: checkbox, title, due, priority bar, recurring mark. |
| `TasksState.qml` | Singleton shared by every bar: loads the backend, runs the refresh timers, keeps the cache. |
| `qmldir` | Declares `TasksState` as a singleton. |
| `tasks-logic.js` | Pure: grouping into Overdue, Today, Upcoming and No date, the badge count, sorting, the next task due. |
| `backends/TickTickBackend.qml` | The TickTick backend. |
| `backends/TodoistBackend.qml` | The Todoist backend. |
| `TasksTooltip.qml` | The tooltip, styled like the popup, as Drives' tooltip is. |
| `backends/HttpClient.qml` | Shared by the backends: sends requests and aborts any that take over 15 seconds, since Qt's `XMLHttpRequest` has no timeout. |
| `backends/http-logic.js` | Pure: sorts a reply into ok or an error kind, the user's message for each kind, the wait after a 429, log lines. |
| `backends/ticktick-map.js` | Pure: TickTick JSON to and from normalized tasks and requests. |
| `backends/todoist-map.js` | Pure: Todoist JSON to and from normalized tasks and requests. |
| `.tests/*.test.js` | `node --test` for every `.js` file. |
| `manifest.json`, `README.md`, `LICENSE` | As in the other addons. |

## The backend contract

`Tasks.qml` and `TasksState.qml` know only this. Every backend is a QML component with:

**Inputs**, set by `TasksState`:

- `token` (string): from `.env`. `""` when missing.
- `projectId` (string): `""` for all projects.
- `daysAhead` (int): how far Upcoming reaches.
- `showUndated` (bool): whether to fetch tasks with no date.

**Properties** it keeps:

- `tasks` (list): normalized tasks.
- `projects` (list): `{id, name}`, in the service's order.
- `busy` (bool): a request is running.
- `errorKind` (string): `""` after a success, or `auth`, `offline`, `rate`, `bad` or `http`. `TasksState` turns it into
  the user's message.
- `configured` (bool): `token` isn't empty.
- `serviceName` (string): "TickTick", "Todoist".
- `webUrl` (string): the service's web app.
- `appPath` (string): the desktop app's executable, with `%NAME%` variables that `TasksState.appFile` expands and checks.

**Functions**:

- `refresh()`: fetches the open tasks from overdue to `daysAhead` days ahead, in `projectId` or all projects. When
  `showUndated` is on, it also fetches the open tasks with no date: in `projectId`, or in the Inbox when `projectId` is
  `""`, since the Inbox is where jotted tasks wait to be sorted. Undated tasks in every project would be most of
  some people's lists.
- `complete(task, done)`: completes one task, then calls `done(ok)`.
- `create(title, projectId, dueToday, done)`: creates a task with no date, or due today when `dueToday` is true; a
  `projectId` of `""` puts it in the service's Inbox. Then calls `done(ok)`.
- `loadProjects()`: fills `projects`.

Each function reports a failure through `errorKind`, and `complete` and `create` also through `done(ok)`, so the popup
can restore a row or keep a typed title.

**A normalized task**:

| Field | Type | Meaning |
| --- | --- | --- |
| `id` | string | The service's id |
| `projectId` | string | The service's project id |
| `title` | string | |
| `due` | Date or null | When it's due; for an all-day task, midnight local time of that day; null for no date |
| `allDay` | bool | No time of day |
| `priority` | int | 0 none, 1 low, 2 medium, 3 high |
| `recurring` | bool | Repeats |

Priorities map as follows: TickTick 0, 1, 3, 5 become 0, 1, 2, 3. Todoist 1, 2, 3, 4 (4 is its "p1") become 0, 1, 2, 3.

Adding a backend means a `NameBackend.qml`, a `name-map.js` with its tests, and one more value for `service`.

### TickTick

- `refresh()`: `POST /task/filter` with the project (when set), open status, and due dates up to the end of
  `daysAhead`: `{projectIds, endDate, status: [0]}`, with dates such as `2026-12-06T05:00:00.000+0000`. For undated
  tasks, `GET /project/{projectId}/data`, or `GET /project/inbox/data` for the Inbox, keeping the tasks with no
  `dueDate`. Both checked against the live API on 2026-12-06.
- `complete(task)`: `POST /project/{projectId}/task/{taskId}/complete`.
- `create(title, projectId, dueToday)`: `POST /task` with the title, the project when set, and an all-day due date
  of today when `dueToday`.
- `loadProjects()`: `GET /project`. TickTick lists the Inbox apart from projects; the project choice offers "All
  projects", then the projects.

### Todoist

- `refresh()`: with a project, `GET /tasks?project_id=`, then keeps the tasks due within the range. Without one,
  `GET /tasks/filter?query=overdue | next N days`. Undated tasks come from the project's list, or from
  `GET /tasks?project_id=` with the Inbox's id (the project marked `inbox_project`) when no project is set. Every list
  follows `cursor` until the last page. The query is confirmed in the live check, since there's no Todoist account to
  test against before then.
- `complete(task)`: `POST /tasks/{id}/close`.
- `create(title, projectId, dueToday)`: `POST /tasks` with `content`, the project when set, and `due_string: "today"`
  when `dueToday`.
- `loadProjects()`: `GET /projects`, every page.

## The widget

### On the bar

- A checklist glyph (`icon`), always shown unless `hideWhenEmpty` is on and nothing is due.
- A badge at the glyph's top right, when anything is overdue or due today. Undated tasks don't count:
  - `badgeStyle: "count"`: a small pill with the number, like Windows taskbar badges.
  - `badgeStyle: "dot"`: a 6 px dot, as YASB's Notifications and GitHub widgets draw it.
  - Coloured `overdueBadgeColor` when anything is overdue, otherwise `badgeColor`.
- When the token is missing or the last refresh failed, the glyph becomes a warning sign in `problemColor`
  (`theme.colors.critical`), with no badge. An `!` badge reads as the number 1.
- Tooltip: the next task due ("Pay rent, 5 PM"), or "Nothing due today", or the error. A second line says "Right
  click opens the TickTick app" or "Right click opens TickTick on the web".

### The popup

A `BackdropPopup`, following the YASB skill's popup rules.

- **Header**: "TickTick · All projects" (or the project's name), a refresh button, and an open button that does
  what a right click does.
- **Quick-add**: a text field, focused when the popup opens. Enter creates the task in the chosen project, or the
  Inbox, with no date, or due today when `quickAddDue` is `"today"`. The field's placeholder says where it goes
  ("Add to Inbox"). The field clears when the service confirms; on failure the title stays and the error line shows.
- **The list**: a `ListView` over one model kept in group order, with `section.property` for **Overdue**, **Today**,
  **Upcoming** and **No date**. No date comes last, in the service's order, and shows only when `showUndated` is on. Each row:
  - a checkbox;
  - the title, elided;
  - the time (Overdue, Today) or the date (Upcoming), nothing for an all-day task due today or a task with no date;
  - a priority bar on the left edge: high `critical`, medium `warning`, low `accent`, none hidden;
  - a recurring mark after the title.
- **Completing**: a tick hides the row at once and calls `complete()`. On failure the row comes back and the error
  line shows. A recurring task comes back at its next date on the refresh that follows.
- **Empty**: "Nothing due" with the range ("in the next 7 days"); quick-add stays.
- **No token**: in place of the list, where to find the service's token and the `.env` line to add, such as
  `TICKTICK_TOKEN=...`, with a note that YASB needs a reload after editing `.env`.
- **Error line**: one line at the bottom, in `critical`, for the last error; it clears on the next success.

### Refresh

- Every `popupRefresh` seconds while the popup is open.
- Every `backgroundInterval` minutes while it's closed, when `backgroundRefresh` is on.
- At once after a successful complete or create, and when the popup opens if the last refresh is older than
  `popupRefresh`.
- `TasksState` is a singleton, so every bar shares one backend and one set of timers.

### The cache

`TasksState` saves the last task list and the time it was fetched to
`%LOCALAPPDATA%\YASB\avodahrwx.tasks.cache.json` with `FileStore`, and reads it at start, so the badge shows before
the first fetch. The cache holds the normalized tasks and never the token. A cache from another service or project is
ignored.

## Settings

In `Tasks.qml`'s `component Settings`, each with its default:

| Setting | Default | Notes |
| --- | --- | --- |
| `service` | `"ticktick"` | `"ticktick"` or `"todoist"` |
| `projectId` | `""` | `""` for all projects |
| `daysAhead` | `7` | 1 to 30 |
| `showUndated` | `true` | The No date section |
| `quickAddDue` | `"none"` | `"none"` jots an undated task; `"today"` makes it due today |
| `popupRefresh` | `60` | Seconds, 15 to 600 |
| `backgroundRefresh` | `true` | |
| `backgroundInterval` | `10` | Minutes, 1 to 120 |
| `openIn` | `"app"` | `"app"` (the desktop app, or the web app when there's none) or `"web"` |
| `hideWhenEmpty` | `false` | Off, so quick-add is always one click away |
| `badgeStyle` | `"count"` | `"count"` or `"dot"` |
| `badgeColor` | `theme.colors.warning` | |
| `overdueBadgeColor` | `theme.colors.critical` | |
| `icon` | a checklist glyph | Segoe Fluent Icons, as `"\uXXXX"` |
| Fonts and popup colours | the theme's | As in YASB's own widgets |

**Tokens** come only from `.env`, through `Environment`: `TICKTICK_TOKEN` and `TODOIST_TOKEN`. They're never a
setting, never in the settings file, and never shown in Prefs.

**Without Prefs**, a user changes settings in a widget of their own that wraps Tasks:

```qml
import "../avodahrwx.tasks" as Addon

Addon.Tasks {
    settings {
        service: "todoist"
        daysAhead: 3
    }
}
```

**With Prefs**, `prefsItems` offers: service and project (choices; the project names come from `loadProjects()`),
`daysAhead`, `showUndated`, `quickAddDue`, `openIn`, `backgroundRefresh`, `backgroundInterval` and `badgeStyle`. Colours and fonts stay out of the panel.
A valid value from Prefs wins; otherwise the widget's own setting applies, from its default or a wrapper. The panel
shows the widget's own setting as each entry's default.

If the chosen project no longer exists, Tasks shows all projects and the header says "Project not found, showing all".

## Errors

`http-logic.js` sorts every failure into a kind, and `TasksState` shows one message for it:

| Case | The user sees | Tasks does |
| --- | --- | --- |
| No token | The how-to in the popup; the warning glyph | Makes no requests |
| 401 or 403 | "TickTick rejected the token" | Stops refreshing until YASB reloads |
| Offline or 15 s timeout | "Can't reach TickTick, showing tasks from 10:42" | Keeps the list; tries again on the next refresh |
| 429 | Nothing at first | Doubles the wait before the next refresh, up to 30 minutes; back to normal after a success |
| Complete or create fails | The error line | Restores the row, or keeps the typed title |
| A reply it can't read | "TickTick sent something unexpected" | Logs the status and endpoint |

Log lines go to `yasb.log` with the service, the endpoint and the status. They never include the token or task titles.

## Catelier

Catelier ships Tasks:

- `tools\sync-tasks.ps1` copies the addon into `catelier\widgets\avodahrwx.tasks`, and `tests/` checks the copy
  matches, as for Prefs, Displays and Drives.
- Like Drives, the addon itself declares `hoverHighlight: true` for Taboret and reads Purrlescence's extras with
  fallbacks, so Catelier lists it directly, with no wrapper.
- `config.yaml`: `avodahrwx.tasks` first in the primary bar's `status` pill, before Updates, GitHub and Notifications.
- The repository's `.github` folder, which holds the specs and plans, isn't copied, like every dot folder.
- `README.md` and `docs/how-it-fits-together.md` list it, and the README says how to add a token to `.env`.

## Testing

- `node --test` for every `.js` file:
  - `tasks-logic.js`: grouping across midnight, all-day, timed and undated tasks, the badge count, sorting, the next
    task due.
  - `ticktick-map.js` and `todoist-map.js`: real reply shapes (recorded once, with titles replaced), priority mapping,
    recurring flags, the request bodies.
  - `http-logic.js`: every row of the errors table, the wait after repeated 429s, and log lines.
- A test that the token never appears in a log line or in the cache file.
- The YASB skill's `check.py` compiles every QML file against YASB.
- The user checks it live: TickTick on their account, Todoist on a free account.
