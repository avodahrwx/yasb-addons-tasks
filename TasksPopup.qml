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
    // The token form: shown without a token, after the service rejects one, or when you choose to change it
    property bool changingToken: false
    readonly property bool askToken: !backend.configured || TasksState.authFailed || changingToken
    // The rows last put in the model, as JSON
    property string shownRows: ""
    readonly property var backend: TasksState.backend
    readonly property var config: TasksState.config
    readonly property var rows: Logic.group(TasksState.visibleTasks, new Date(TasksState.now), config.daysAhead, config.showUndated)
    readonly property string where: TasksState.projectName !== "" ? TasksState.projectName
        : config.projectId !== "" && !TasksState.projectMissing ? qsTr("the project") : qsTr("Inbox")
    readonly property string errorText: actionError !== "" ? actionError : TasksState.error

    // The quick-add field takes the keyboard when the popup opens, or the token field while it asks for a token
    function focusQuickAdd() {
        if (askToken)
            tokenField.forceActiveFocus()
        else
            quickAdd.forceActiveFocus()
    }

    function sectionTitle(section: string): string {
        return section === "overdue" ? qsTr("Overdue") : section === "today" ? qsTr("Today")
            : section === "upcoming" ? qsTr("Upcoming") : qsTr("No date")
    }

    // The model is rebuilt from rows, in their order, so ListView's sections follow it
    // rows re-evaluates on every clock tick and refresh. Refilling the model resets the scroll position,
    // so skip it when nothing changed and put the scroll back when something did
    function rebuild() {
        const now = new Date(TasksState.now)
        const items = []
        for (const row of rows)
            items.push({
                taskId: row.task.id, title: row.task.title, dueMs: row.task.due === null ? -1 : row.task.due.getTime(),
                priority: row.task.priority, recurring: row.task.recurring, section: row.section,
                dueKind: Logic.dueKind(row.task, row.section, now),
            })
        const json = JSON.stringify(items)
        if (json === shownRows)
            return
        shownRows = json
        const scrolled = list.contentY
        taskModel.clear()
        for (const item of items)
            taskModel.append(item)
        list.contentY = Math.min(scrolled, Math.max(0, list.contentHeight - list.height))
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
                quickAdd.forceActiveFocus()
                content.actionError = ""
            } else {
                content.actionError = qsTr("Couldn't add the task")
            }
        })
    }

    // done(ok) tells the row whether the tick held, so it can uncheck its box when it didn't
    function tick(taskId: string, done: var) {
        const task = TasksState.visibleTasks.find(item => item.id === taskId)
        if (task === undefined) {
            done(false)
            return
        }
        TasksState.complete(task, ok => {
            content.actionError = ok ? "" : qsTr("Couldn't complete the task")
            done(ok)
        })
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
            text: content.backend.serviceName + (content.config.projectId === "" ? " · " + qsTr("All projects")
                : TasksState.projectMissing ? " · " + qsTr("Project not found, showing all")
                : TasksState.projectName !== "" ? " · " + TasksState.projectName : "")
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
            ToolTip.text: Accessible.name
            ToolTip.visible: hovered
            ToolTip.delay: 500
            onClicked: TasksState.refresh()
        }

        ToolButton {
            text: content.settings.icons.token
            font: content.settings.popupIconFont
            visible: content.backend.configured && !content.askToken
            Accessible.name: qsTr("Change your %1 token").arg(content.backend.serviceName)
            ToolTip.text: Accessible.name
            ToolTip.visible: hovered
            ToolTip.delay: 500
            onClicked: content.changingToken = true
        }

        ToolButton {
            text: content.settings.icons.open
            font: content.settings.popupIconFont
            Accessible.name: qsTr("Open %1").arg(content.backend.serviceName)
            ToolTip.text: Accessible.name
            ToolTip.visible: hovered
            ToolTip.delay: 500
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
        visible: content.backend.configured && !content.askToken
        readOnly: content.adding
        font: content.settings.popupFont
        placeholderText: content.config.quickAddDue === "today" ? qsTr("Add to %1 for today").arg(content.where)
            : qsTr("Add to %1").arg(content.where)
        Accessible.name: placeholderText
        onAccepted: content.add()
    }

    // The popup's side padding sits inside the list, which clips while it scrolls, so a row's focus ring has room
    ListView {
        id: list

        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, content.settings.listMaxHeight)
        visible: content.backend.configured && !content.askToken && count > 0
        clip: true
        model: taskModel
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {}
        section.property: "section"
        section.delegate: Component {
            Text {
                required property string section

                x: content.settings.popupPadding
                width: ListView.view.width - 2 * content.settings.popupPadding
                topPadding: 8
                bottomPadding: 4
                text: content.sectionTitle(section)
                textFormat: Text.PlainText
                color: content.settings.popupSecondaryTextColor
                font: content.settings.popupSmallFont
            }
        }
        delegate: TaskRow {
            id: taskRow

            x: content.settings.popupPadding
            width: ListView.view.width - 2 * content.settings.popupPadding
            settings: content.settings
            // After a refused tick the list may already have rebuilt this row, and a destroyed row reads as null
            onTicked: taskId => content.tick(taskId, ok => {
                if (!ok && taskRow)
                    taskRow.reset()
            })
        }
    }

    Text {
        Layout.fillWidth: true
        Layout.margins: content.settings.popupPadding
        visible: content.backend.configured && !content.askToken && list.count === 0
            && !(TasksState.fetchedAt === 0 && TasksState.error !== "")
        wrapMode: Text.Wrap
        text: content.backend.busy && TasksState.fetchedAt === 0 ? qsTr("Reading...")
            : qsTr("Nothing due in the next %n day(s)", "", content.config.daysAhead)
        textFormat: Text.PlainText
        color: content.settings.popupSecondaryTextColor
        font: content.settings.popupFont
    }

    // The token form: where to find the token, a field to paste it in, and Save. Escape puts a change away without
    // closing the popup
    ColumnLayout {
        id: tokenForm

        Layout.fillWidth: true
        Layout.margins: content.settings.popupPadding
        visible: content.askToken
        spacing: 8
        onVisibleChanged: {
            tokenField.clear()
            if (visible)
                Qt.callLater(() => tokenField.forceActiveFocus())
        }

        function save() {
            if (tokenField.text.trim() === "")
                return
            if (TasksState.saveToken(tokenField.text)) {
                content.changingToken = false
                content.actionError = ""
            } else {
                content.actionError = qsTr("Couldn't save the token")
            }
        }

        Text {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: (TasksState.authFailed ? qsTr("%1 didn't accept your token. Paste a new one.")
                : qsTr("Tasks needs your %1 API token.")).arg(content.backend.serviceName)
                + "\n" + content.backend.tokenHelp
            textFormat: Text.PlainText
            color: content.settings.popupTextColor
            font: content.settings.popupFont
        }

        TextField {
            id: tokenField

            Layout.fillWidth: true
            font: content.settings.popupFont
            echoMode: TextInput.Password
            placeholderText: qsTr("API token")
            Accessible.name: qsTr("Your %1 API token").arg(content.backend.serviceName)
            onAccepted: tokenForm.save()
            Keys.onShortcutOverride: event => event.accepted = event.key === Qt.Key_Escape && content.changingToken
            Keys.onEscapePressed: content.changingToken = false
        }

        RowLayout {
            Layout.alignment: Qt.AlignRight
            spacing: 8

            Button {
                visible: content.changingToken
                text: qsTr("Cancel")
                font: content.settings.popupFont
                onClicked: content.changingToken = false
            }

            Button {
                text: qsTr("Save")
                highlighted: true
                enabled: tokenField.text.trim() !== ""
                font: content.settings.popupFont
                onClicked: tokenForm.save()
            }
        }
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
