"""Writes the yasb-uxlint cases for Tasks: its situations under YASB's default theme and Purrlescence, in dark and
light mode, on a top bar at 100%; then its first situation on the other edges, at 150% and 200%, on a fresh start, on
a small screen and on two bars.

    python .uxlint-tests/make-cases.py

Run it again before each run, as some fixtures hold times relative to now. Then render the cases on the screen with
the yasb-uxlint skill's runner, from a clone of yasb-uxlint beside this repository or the installed skill:

    python <yasb-uxlint skill>/scripts/run_cases.py --yasb <YASB> --cases .uxlint-tests/cases \
        --runs .uxlint-tests/out --full --title "Tasks"

Each run goes in .uxlint-tests/out/runs/<date and time>, compared with the newest baseline, and
.uxlint-tests/out/latest.html opens its report. At a release, add --save-baseline <version>.

The Purrlescence cases need a clone of catelier beside this repository.

The cases and fixtures are written again on every run, and out/ holds the pictures: none of them are committed.
"""

import copy
import datetime
import json
import shutil
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parent
PROJECTS = REPO.parent
CASES = HERE / "cases"
FIXTURES = HERE / "fixtures"
ADDON = "avodahrwx.tasks"
# The yasb-uxlint skill's stand-in for an addon's script: prints fake-output.json from its folder
FAKE_SCRIPT = "../print-json.ps1"
# The other addons and the theme these cases use, from clones beside this repository
SIBLINGS = {"avodahrwx.prefs": "yasb-addons-prefs", "avodahrwx.displays": "yasb-addons-displays",
            "avodahrwx.drives": "yasb-addons-drives", "avodahrwx.tasks": "yasb-addons-tasks",
            "avodahrwx.purrlescence": "catelier/catelier/themes/avodahrwx.purrlescence"}
THEMES = ["default", "avodahrwx.purrlescence"]
SCHEMES = ["dark", "light"]
EDGES = ["top", "bottom", "left", "right"]
SCALES = [1.0, 1.5, 2.0]


def addon_path(addon_id: str) -> str:
    """An addon's folder as a case gives it, relative to the cases folder."""
    return "../.." if addon_id == ADDON else "../../../" + SIBLINGS[addon_id]


def write(name: str, data: object) -> str:
    """A fixture, as JSON unless it's text already, with its path as a case gives it."""
    path = FIXTURES / name
    path.write_text(data if isinstance(data, str) else json.dumps(data, indent=2, ensure_ascii=False) + "\n",
                    encoding="utf-8")
    return f"../fixtures/{name}"


def fake(addon: str, output: str) -> dict:
    """Swaps the addon's script, such as drives.ps1, for one that prints output."""
    script = addon.split(".", 1)[1] + ".ps1"
    return {f"{addon}/{script}": FAKE_SCRIPT, f"{addon}/fake-output.json": output}


TASKS_PORT = 18090

SITUATIONS = {"no-token": "No token set", "rejected-token": "A token the service rejects",
              "ticktick": "Tasks from TickTick", "todoist": "Tasks from Todoist", "nothing-due": "Nothing due",
              "changing-token": "Changing the token"}


def ticktick_tasks(count: int) -> list:
    now = datetime.datetime.now(datetime.timezone.utc)
    titles = ["Water the plants", "Send the invoice", "Call the garage", "Book the dentist", "Renew the domain",
              "Back up the laptop", "Order printer ink", "Pay the electric bill", "Plan the weekend", "Read chapter 4"]
    tasks = []
    for number in range(count):
        due = now + datetime.timedelta(days=number - 2, hours=number)
        stamp = due.strftime("%Y-%m-%dT%H:%M:%S.000+0000")
        tasks.append({"id": f"t{number}", "projectId": "p1", "title": titles[number % len(titles)],
                      "startDate": stamp, "dueDate": stamp, "timeZone": "UTC", "isAllDay": number % 3 == 0,
                      "priority": 0, "status": 0, "tags": [], "kind": "TEXT"})
    return tasks


def matrix() -> dict:
    own = "../../.tests/fixtures/"
    ticktick_api = {"port": TASKS_PORT, "routes": {
        "/task/filter": write("ticktick-filter.json", ticktick_tasks(6)),
        "/project": own + "ticktick-projects.json",
        "/project/inbox/data": write("ticktick-inbox.json", {"tasks": [], "columns": []})}}
    page = json.loads((REPO / ".tests" / "fixtures" / "todoist-tasks-page1.json").read_text(encoding="utf-8"))
    page["next_cursor"] = None
    todoist_api = {"port": TASKS_PORT, "routes": {
        "/tasks/filter": write("todoist-tasks.json", page),
        "/projects": own + "todoist-projects.json",
        "default": write("todoist-empty.json", {"results": [], "next_cursor": None})}}
    at = {ADDON: {"serviceAddress": f"http://127.0.0.1:{TASKS_PORT}"}}
    # The tokens Tasks keeps in its data folder, as the popup saves them
    tokens = "local/YASB/data/avodahrwx.tasks/tokens.json"
    ticktick_token = {tokens: write("tokens-ticktick.json", {"ticktick": "fake", "todoist": ""})}
    todoist_token = {tokens: write("tokens-todoist.json", {"ticktick": "", "todoist": "fake"})}
    return {
        "open": ADDON, "widgets": [ADDON], "wait": 4000,
        "variants": {
            "ticktick": {"files": ticktick_token, "settings": at, "serve": [ticktick_api]},
            "no-token": {},
            "rejected-token": {"files": ticktick_token, "settings": at,
                               "serve": [{"port": TASKS_PORT, "status": 401, "routes": {}}],
                               "allow": ["failed with 401"]},
            "todoist": {"files": todoist_token, "settings": {ADDON: at[ADDON] | {"service": "todoist"}},
                        "serve": [todoist_api]},
            "nothing-due": {"files": ticktick_token, "settings": at, "serve": [{
                "port": TASKS_PORT, "routes": ticktick_api["routes"] | {
                    "/task/filter": write("ticktick-none.json", [])}}]},
            "changing-token": {"files": ticktick_token, "settings": at, "serve": [ticktick_api],
                               "actions": [{"widget": ADDON, "eval": "popupContent.changingToken = true"}]},
        },
    }


def case_for(matrix: dict, variant: str, theme: str, scheme: str, edge: str, scale: float, revision: int) -> dict:
    part = copy.deepcopy(matrix["variants"][variant])
    theme = part.pop("theme", theme)
    case = {key: copy.deepcopy(value) for key, value in matrix.items() if key != "variants"}
    for key, value in part.items():
        case[key] = case.get(key, []) + value if key == "expect" else value
    case["addons"] = {addon_id: addon_path(addon_id) for addon_id in case["widgets"]}
    if theme != "default":
        case["addons"][theme] = addon_path(theme)
    tag = "default" if theme == "default" else "purr"
    short = ADDON.split(".", 1)[1]
    case["situation"] = SITUATIONS.get(variant, variant.replace("-", " "))
    case.update(name=f"{short}-{variant}-{tag}-{scheme}-{edge}-{int(scale * 100)}-r{revision}", theme=theme,
                scheme=scheme, edge=edge, scale=scale, revision=revision)
    return case


def expand(matrix: dict) -> list[dict]:
    variants = list(matrix["variants"])
    cases = [case_for(matrix, variant, theme, scheme, "top", 1.0, 1)
             for variant in variants for theme in THEMES for scheme in SCHEMES]
    first = variants[0]
    cases += [case_for(matrix, first, "default", "dark", edge, 1.0, 1) for edge in EDGES[1:]]
    cases += [case_for(matrix, first, "default", "dark", "top", scale, 1) for scale in SCALES[1:]]
    cases.append(case_for(matrix, first, "default", "dark", "top", 1.0, 0))
    # A laptop at 150%, and two bars, each once
    small = case_for(matrix, first, "default", "dark", "top", 1.5, 1)
    small.update(name=small["name"].replace(f"-{first}-", f"-{first}-small-screen-", 1),
                 situation=small["situation"] + ", on a 1366 x 768 screen", screen={"width": 1366, "height": 768})
    two = case_for(matrix, first, "default", "dark", "top", 1.0, 1)
    two.update(name=two["name"].replace(f"-{first}-", f"-{first}-two-bars-", 1),
               situation=two["situation"] + ", on two bars", bars=2)
    cases += [small, two]
    unique = {case["name"]: case for case in cases}
    return list(unique.values())


def main() -> None:
    for folder in (CASES, FIXTURES):
        shutil.rmtree(folder, ignore_errors=True)
        folder.mkdir()
    cases = expand(matrix())
    for case in cases:
        (CASES / f"{case['name']}.json").write_text(json.dumps(case, indent=2, ensure_ascii=False) + "\n",
                                                    encoding="utf-8")
    print(f"{len(cases)} cases in {CASES}")


if __name__ == "__main__":
    main()
