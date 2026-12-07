pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Yasb.Common
import "tasks-logic.js" as Logic

// What the Tasks popup shows: the header, quick-add, the tasks grouped by section, and one line for the last error.
// Tasks.qml puts it in its BackdropPopup
ColumnLayout {
    id: content

    required property var settings

    // The last failed tick or add, until the next success
    property string actionError: ""
    property bool adding: false
    readonly property var backend: TasksState.backend
    readonly property var config: TasksState.config
    readonly property var rows: Logic.group(TasksState.visibleTasks, new Date(TasksState.now), config.daysAhead, config.showUndated)
    readonly property string where: TasksState.projectName !== "" ? TasksState.projectName : qsTr("Inbox")
    readonly property string errorText: actionError !== "" ? actionError : TasksState.error

    function focusQuickAdd() {
        quickAdd.forceActiveFocus()
    }

    function sectionTitle(section: string): string {
        return section === "overdue" ? qsTr("Overdue") : section === "today" ? qsTr("Today")
            : section === "upcoming" ? qsTr("Upcoming") : qsTr("No date")
    }

    // The model is rebuilt from rows, in their order, so ListView's sections follow it
    function rebuild() {
        const now = new Date(TasksState.now)
        taskModel.clear()
        for (const row of rows)
            taskModel.append({
                taskId: row.task.id, title: row.task.title, dueMs: row.task.due === null ? -1 : row.task.due.getTime(),
                priority: row.task.priority, recurring: row.task.recurring, section: row.section,
                dueKind: Logic.dueKind(row.task, row.section, now),
            })
    }

    function add() {
        const title = quickAdd.text.trim()
        if (title === "" || adding)
            return
        adding = true
        TasksState.create(title, ok => {
            content.adding = false
            if (ok) {
                quickAdd.clear()
                content.actionError = ""
            } else {
                content.actionError = qsTr("Couldn't add the task")
            }
        })
    }

    function tick(taskId: string) {
        const task = TasksState.visibleTasks.find(item => item.id === taskId)
        if (task === undefined)
            return
        TasksState.complete(task, ok => content.actionError = ok ? "" : qsTr("Couldn't complete the task"))
    }

    onRowsChanged: rebuild()
    Component.onCompleted: rebuild()

    spacing: 0

    ListModel {
        id: taskModel
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.margins: content.settings.popupPadding
        Layout.bottomMargin: 8
        spacing: 4

        Text {
            Layout.fillWidth: true
            text: content.backend.serviceName + " · " + (content.config.projectId === "" ? qsTr("All projects")
                : TasksState.projectMissing ? qsTr("Project not found, showing all") : TasksState.projectName)
            elide: Text.ElideRight
            textFormat: Text.PlainText
            color: content.settings.popupTextColor
            font: content.settings.popupTitleFont
        }

        ToolButton {
            text: content.settings.icons.refresh
            font: content.settings.popupIconFont
            enabled: content.backend.configured && !content.backend.busy
            Accessible.name: qsTr("Refresh")
            onClicked: TasksState.refresh()
        }

        ToolButton {
            text: content.settings.icons.open
            font: content.settings.popupIconFont
            Accessible.name: qsTr("Open %1").arg(content.backend.serviceName)
            onClicked: TasksState.openService()
        }
    }

    LoadingLine {
        Layout.fillWidth: true
        running: content.backend.busy || content.adding
        trackColor: content.settings.popupDividerColor
    }

    TextField {
        id: quickAdd

        Layout.fillWidth: true
        Layout.margins: content.settings.popupPadding
        visible: content.backend.configured
        enabled: !content.adding
        font: content.settings.popupFont
        placeholderText: content.config.quickAddDue === "today" ? qsTr("Add to %1 for today").arg(content.where)
            : qsTr("Add to %1").arg(content.where)
        Accessible.name: placeholderText
        onAccepted: content.add()
    }

    ListView {
        id: list

        Layout.fillWidth: true
        Layout.leftMargin: content.settings.popupPadding
        Layout.rightMargin: content.settings.popupPadding
        Layout.preferredHeight: Math.min(contentHeight, content.settings.listMaxHeight)
        visible: content.backend.configured && count > 0
        clip: true
        model: taskModel
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {}
        section.property: "section"
        section.delegate: Component {
            Text {
                required property string section

                width: ListView.view.width
                topPadding: 8
                bottomPadding: 4
                text: content.sectionTitle(section)
                textFormat: Text.PlainText
                color: content.settings.popupSecondaryTextColor
                font: content.settings.popupSmallFont
            }
        }
        delegate: TaskRow {
            width: ListView.view.width
            settings: content.settings
            onTicked: taskId => content.tick(taskId)
        }
    }

    Text {
        Layout.fillWidth: true
        Layout.margins: content.settings.popupPadding
        visible: content.backend.configured && list.count === 0
        wrapMode: Text.Wrap
        text: content.backend.busy && TasksState.fetchedAt === 0 ? qsTr("Reading...")
            : qsTr("Nothing due in the next %n day(s)", "", content.config.daysAhead)
        textFormat: Text.PlainText
        color: content.settings.popupSecondaryTextColor
        font: content.settings.popupFont
    }

    // No token: where to find it and the .env line to add
    Text {
        Layout.fillWidth: true
        Layout.margins: content.settings.popupPadding
        visible: !content.backend.configured
        wrapMode: Text.Wrap
        text: qsTr("Tasks needs your %1 token.").arg(content.backend.serviceName) + "\n\n"
            + content.backend.tokenHelp + "\n\n"
            + qsTr("Add this line to the .env file in YASB's config folder, then reload YASB:") + "\n"
            + content.backend.tokenName + "=your-token"
        textFormat: Text.PlainText
        color: content.settings.popupTextColor
        font: content.settings.popupFont
    }

    Text {
        Layout.fillWidth: true
        Layout.margins: content.settings.popupPadding
        Layout.topMargin: 4
        visible: text !== ""
        wrapMode: Text.Wrap
        text: content.errorText
        textFormat: Text.PlainText
        color: content.settings.criticalColor
        font: content.settings.popupSmallFont
    }
}
