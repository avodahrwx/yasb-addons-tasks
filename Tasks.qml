pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import "tasks-logic.js" as Logic

// Tasks: what's due from TickTick or Todoist. The bar shows a checklist with a badge for what's overdue or due today;
// the popup lists overdue, today's, upcoming and undated tasks to tick off, under a field that jots new ones. Right
// click opens the service. The popup asks for your API token, kept in the widget's data folder
Item {
    id: root

    // A click opens a popup or menu, so the Taboret layout highlights it while the pointer is over it
    readonly property bool hoverHighlight: true

    component Icons: QtObject {
        property string task
        property string warning
        property string recurring
        property string refresh
        property string open
        property string token
    }

    component Settings: QtObject {
        required property Theme theme
        readonly property var purr: theme["purrlescence"] ?? null // qmllint disable missing-property

        // "ticktick" or "todoist"
        property string service: "ticktick"
        // A project's id, or "" for all projects
        property string projectId: ""
        // How far Upcoming reaches, in days
        property int daysAhead: 7
        // The No date section: undated tasks in the project, or in the Inbox for all projects
        property bool showUndated: true
        // What quick-add jots: "none" for no date, "today" for due today
        property string quickAddDue: "none"
        // What a right click opens: "app" (the desktop app, or the web app when there's none) or "web"
        property string openIn: "app"
        // Seconds between refreshes while the popup is open
        property int popupRefresh: 60
        // Refresh while the popup is closed, every backgroundInterval minutes
        property bool backgroundRefresh: true
        property int backgroundInterval: 10
        // Hide the button when nothing is due. Off, so quick-add is always one click away
        property bool hideWhenEmpty: false
        // "count" for a number, "dot" for a dot like YASB's Notifications
        property string badgeStyle: "count"
        // The service's API address, such as http://127.0.0.1:18090. Leave it empty: it's for tests, which point it at
        // a fake server, and your token is sent to it
        property string serviceAddress: ""
        property color badgeColor: theme.colors.warning
        property color overdueBadgeColor: theme.colors.critical
        property color badgeTextColor: theme.colors.textOnAccent
        property color textColor: theme.colors.textSecondary
        // The glyph turns into a warning sign in this colour when the token is missing or a refresh fails
        property color problemColor: theme.colors.critical
        property color criticalColor: theme.colors.critical
        property color priorityHighColor: theme.colors.critical
        property color priorityMediumColor: theme.colors.warning
        property color priorityLowColor: theme.colors.accent
        property font iconFont
        iconFont.family: theme.bar.iconFont.family
        iconFont.weight: theme.bar.iconFont.weight
        iconFont.variableAxes: theme.bar.iconFont.variableAxes
        property int iconSize: theme.bar.iconFont.pixelSize
        readonly property Icons icons: Icons {
            task: "\ue9d5"
            warning: "\ue7ba"
            recurring: "\ue8ee"
            refresh: "\ue72c"
            open: "\ue8a7"
            token: "\ue8d7"
        }
        property real itemRadius: purr?.itemRadius ?? 4
        property int rowSpacing: purr?.rowSpacing ?? 8
        property int popupPadding: purr?.popupPadding ?? 12
        property int popupWidth: 360
        property int listMaxHeight: 420
        property color popupColor: theme.popup.background
        property color popupBorderColor: theme.popup.border
        property color popupTextColor: theme.colors.text
        property color popupSecondaryTextColor: theme.colors.textSecondary
        property color popupDividerColor: theme.colors.divider
        property color popupHoverColor: theme.colors.hover
        property real popupRadius: theme.popup.radius
        property real popupGap: theme.popup.gap
        property int popupOpenDuration: theme.popup.openDuration
        property int popupCloseDuration: theme.popup.closeDuration
        property font popupFont
        popupFont.family: theme.popup.font.family
        popupFont.pixelSize: 13
        property font popupSmallFont
        popupSmallFont.family: theme.popup.font.family
        popupSmallFont.pixelSize: 12
        property font popupTitleFont
        popupTitleFont.family: theme.popup.font.family
        popupTitleFont.pixelSize: 15
        popupTitleFont.weight: 600
        property font popupIconFont
        popupIconFont.family: theme.popup.iconFont.family
        popupIconFont.weight: theme.popup.iconFont.weight
        popupIconFont.variableAxes: theme.popup.iconFont.variableAxes
        popupIconFont.pixelSize: 14
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: root.theme
    }
    readonly property string edge: bar.edge

    // Prefs: this widget's section of the settings file, read through PrefsReader so it applies on a bar without
    // Prefs too, and the entries it offers. Prefs calls prefsReload() after each Apply
    readonly property string prefsId: "avodahrwx.tasks"
    readonly property PrefsReader stored: PrefsReader {
        addon: root.prefsId
    }
    readonly property var prefsValues: stored.values

    // Prefs calls this after it saves the settings file
    function prefsReload() {
        stored.reload()
    }
    readonly property string prefsTitle: qsTr("Tasks")

    // The widget's own settings, as Logic.resolveSettings reads them
    readonly property var ownSettings: ({
        service: settings.service, projectId: settings.projectId, daysAhead: settings.daysAhead,
        showUndated: settings.showUndated, quickAddDue: settings.quickAddDue, openIn: settings.openIn,
        popupRefresh: settings.popupRefresh, backgroundRefresh: settings.backgroundRefresh,
        backgroundInterval: settings.backgroundInterval, badgeStyle: settings.badgeStyle,
        hideWhenEmpty: settings.hideWhenEmpty,
    })
    // The defaults Prefs shows: the widget's own settings, checked
    readonly property var defaults: Logic.resolveSettings({}, ownSettings)
    // What applies: a valid Prefs value, otherwise the widget's own
    readonly property var resolved: Logic.resolveSettings(prefsValues, ownSettings)

    readonly property var prefsItems: [
        { label: qsTr("Service"), key: "service", type: "choice", default: defaults.service,
          choices: [{ value: "ticktick", label: "TickTick" }, { value: "todoist", label: "Todoist" }],
          hint: qsTr("The popup asks for its token") },
        { label: qsTr("Project"), key: "projectId", type: "choice", default: defaults.projectId,
          choices: Logic.projectChoices(TasksState.backend.projects, qsTr("All projects"), resolved.projectId,
              qsTr("Project not found")) },
        { label: qsTr("Upcoming"), key: "daysAhead", type: "number", min: 1, max: 30, step: 1, unit: qsTr("days"),
          default: defaults.daysAhead },
        { label: qsTr("Tasks with no date"), key: "showUndated", type: "toggle", default: defaults.showUndated,
          hint: qsTr("From the project, or the Inbox for all projects") },
        { label: qsTr("New tasks"), key: "quickAddDue", type: "choice", default: defaults.quickAddDue,
          choices: [{ value: "none", label: qsTr("No date") }, { value: "today", label: qsTr("Due today") }] },
        { label: qsTr("Right click opens"), key: "openIn", type: "choice", default: defaults.openIn,
          choices: [{ value: "app", label: qsTr("Desktop app") }, { value: "web", label: qsTr("Web") }] },
        { label: qsTr("While the popup is open, refresh every"), key: "popupRefresh", type: "number", min: 15,
          max: 600, step: 15, unit: qsTr("s"), default: defaults.popupRefresh },
        { label: qsTr("Refresh in the background"), key: "backgroundRefresh", type: "toggle",
          default: defaults.backgroundRefresh },
        { label: qsTr("Every"), key: "backgroundInterval", type: "number", min: 1, max: 120, step: 1, unit: qsTr("min"),
          default: defaults.backgroundInterval },
        { label: qsTr("Badge"), key: "badgeStyle", type: "choice", default: defaults.badgeStyle,
          choices: [{ value: "count", label: qsTr("Count") }, { value: "dot", label: qsTr("Dot") }] },
        { label: qsTr("Hide when nothing is due"), key: "hideWhenEmpty", type: "toggle",
          default: defaults.hideWhenEmpty, hint: qsTr("It shows again when something is due, or goes wrong") },
    ]

    readonly property var backend: TasksState.backend
    readonly property var badgeState: Logic.badge(TasksState.visibleTasks, new Date(TasksState.now))
    readonly property var next: Logic.nextDue(TasksState.visibleTasks, new Date(TasksState.now))
    // No token, or the last request failed
    readonly property bool problem: !backend.configured || TasksState.error !== ""
    // When the next task is due, as the tooltip says it: "overdue" for one from an earlier day, "today" for an
    // all-day task due today, otherwise its time
    readonly property string nextWhen: {
        if (next === null)
            return ""
        const now = new Date(TasksState.now)
        if (Logic.dueKind(next, Logic.sectionOf(next, now, 0), now) === "date")
            return qsTr("overdue")
        return next.allDay ? qsTr("today") : next.due.toLocaleTimeString(Qt.locale(), Locale.ShortFormat)
    }
    readonly property string summary: !backend.configured ? qsTr("No %1 token").arg(backend.serviceName)
        : TasksState.error !== "" ? TasksState.error
        : next === null ? qsTr("Nothing due today")
        : next.title + ", " + nextWhen
    readonly property string openHint: resolved.openIn === "app" && TasksState.appFile !== ""
        ? qsTr("Right click opens the %1 app").arg(backend.serviceName)
        : qsTr("Right click opens %1 on the web").arg(backend.serviceName)

    // Later, not inside whichever binding read resolved first: configure() can switch the backend that binding reads
    onResolvedChanged: Qt.callLater(handOver)
    Component.onCompleted: handOver()

    // The address first, since configure() can start a refresh
    function handOver() {
        TasksState.serviceAddress = settings.serviceAddress
        TasksState.configure(resolved)
    }

    // Next to the widget on the bar's side away from the screen edge, kept on the screen
    function placePopup() {
        const start = mapToGlobal(0, 0)
        const gap = settings.popupGap
        let px = edge === "left" ? start.x + width + gap
            : edge === "right" ? start.x - popup.width - gap : start.x + (width - popup.width) / 2
        let py = edge === "top" ? start.y + height + gap
            : edge === "bottom" ? start.y - popup.height - gap : start.y + (height - popup.height) / 2
        const screen = root.Screen
        px = Math.max(screen.virtualX + 8, Math.min(px, screen.virtualX + screen.width - popup.width - 8))
        py = Math.max(screen.virtualY + 8, Math.min(py, screen.virtualY + screen.desktopAvailableHeight - popup.height - 8))
        popup.x = Math.round(px)
        popup.y = Math.round(py)
    }

    function togglePopup() {
        if (popup.visible) {
            popup.close()
            return
        }
        placePopup()
        popup.open()
    }

    visible: !(resolved.hideWhenEmpty && !problem && badgeState.count === 0)
    implicitWidth: glyph.implicitWidth + 4
    implicitHeight: settings.iconSize
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: qsTr("Tasks") + ", " + (problem ? summary : qsTr("%n due", "", badgeState.count))
    Accessible.onPressAction: togglePopup()
    Keys.onReturnPressed: togglePopup()
    Keys.onSpacePressed: togglePopup()

    // True while TasksState counts this widget's popup as open, so it's counted closed exactly once
    property bool popupCounted: false

    function countPopup(open) {
        if (open === popupCounted)
            return
        popupCounted = open
        if (open)
            TasksState.popupOpened()
        else
            TasksState.popupClosed()
    }

    // The popup is a separate window, so hide it when the widget is destroyed. Its onVisibleChanged may not run from
    // here, so count it closed first, or the faster popup refresh would stay on
    Component.onDestruction: {
        countPopup(false)
        popup.hide()
    }

    // Hides the popup with the bar, and keeps it next to the widget when the bar moves or the popup grows
    Connections {
        target: root.Window.window
        function onVisibleChanged() {
            if (!root.Window.window?.visible)
                popup.hide()
        }
        function onXChanged() { if (popup.visible) root.placePopup() }
        function onYChanged() { if (popup.visible) root.placePopup() }
    }

    Connections {
        target: popup
        function onHeightChanged() { if (popup.visible) root.placePopup() }
    }

    Text {
        id: glyph

        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left
        text: root.problem ? root.settings.icons.warning : root.settings.icons.task
        textFormat: Text.PlainText
        color: root.problem ? root.settings.problemColor : root.settings.textColor
        font.family: root.settings.iconFont.family
        font.weight: root.settings.iconFont.weight
        font.variableAxes: root.settings.iconFont.variableAxes
        font.pixelSize: root.settings.iconSize
    }

    // The badge: a count or a dot at the glyph's top right. A problem shows as the warning glyph instead
    Rectangle {
        readonly property bool dot: root.settings.badgeStyle === "dot"

        visible: !root.problem && root.badgeState.count > 0
        x: glyph.x + glyph.width - width / 2 - 1
        y: glyph.y - 2
        height: dot ? 6 : 14
        width: dot ? 6 : Math.max(height, badgeText.implicitWidth + 6)
        radius: height / 2
        color: root.badgeState.overdue ? root.settings.overdueBadgeColor : root.settings.badgeColor

        Text {
            id: badgeText

            anchors.centerIn: parent
            visible: !parent.dot
            text: root.badgeState.count > 99 ? "99+" : String(root.badgeState.count)
            textFormat: Text.PlainText
            color: root.settings.badgeTextColor
            font.family: root.settings.popupFont.family
            font.pixelSize: 10
            font.weight: 700
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton)
                TasksState.openService()
            else
                root.togglePopup()
        }
    }

    TasksTooltip {
        bar: root.bar
        text: root.summary + "\n" + root.openHint
    }

    BackdropPopup {
        id: popup

        property real reveal: 0

        title: qsTr("Tasks")
        width: root.settings.popupWidth
        height: Math.min(popupContent.implicitHeight, root.Screen.desktopAvailableHeight - 40)
        anchor: root
        font: root.settings.popupFont
        theme: root.theme
        backdropItem: surface
        enter: NumberAnimation { target: popup; property: "reveal"; to: 1; duration: root.settings.popupOpenDuration; easing.type: Easing.OutCubic }
        exit: NumberAnimation { target: popup; property: "reveal"; to: 0; duration: root.settings.popupCloseDuration; easing.type: Easing.InCubic }
        onVisibleChanged: {
            if (visible) {
                root.countPopup(true)
                Qt.callLater(popupContent.focusQuickAdd)
            } else {
                reveal = 0
                root.countPopup(false)
                popupContent.changingToken = false
            }
        }

        Rectangle {
            id: surface

            anchors.fill: parent
            radius: root.settings.popupRadius
            color: root.settings.popupColor
            border.width: 1
            border.color: root.settings.popupBorderColor
            opacity: popup.reveal
            scale: 0.85 + popup.reveal * 0.15
            transformOrigin: root.edge === "bottom" ? Item.Bottom : Item.Top

            TasksPopup {
                id: popupContent

                anchors.fill: parent
                settings: root.settings
            }
        }
    }
}
