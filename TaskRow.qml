pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// One task in the Tasks popup: the priority bar, a checkbox, the title, a mark when it repeats, and when it's due.
// Its properties are the roles of TasksPopup's model
Item {
    id: row

    required property var settings
    required property string taskId
    required property string title
    required property double dueMs
    required property int priority
    required property bool recurring
    required property string dueKind

    signal ticked(string taskId)

    readonly property color priorityColor: priority === 3 ? settings.priorityHighColor
        : priority === 2 ? settings.priorityMediumColor : settings.priorityLowColor
    readonly property string dueText: dueKind === "time" ? new Date(dueMs).toLocaleTimeString(Qt.locale(), Locale.ShortFormat)
        : dueKind === "date" ? new Date(dueMs).toLocaleDateString(Qt.locale(), "ddd d MMM") : ""

    // Unchecks the box, for a tick the service refused or a task that's already gone
    function reset() {
        check.checked = false
    }

    implicitHeight: Math.max(check.implicitHeight, 32)

    HoverHandler {
        id: hover
    }

    Rectangle {
        anchors.fill: parent
        radius: row.settings.itemRadius
        color: hover.hovered ? row.settings.popupHoverColor : "transparent"
    }

    Rectangle {
        visible: row.priority > 0
        width: 3
        radius: 1.5
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.topMargin: 6
        anchors.bottomMargin: 6
        color: row.priorityColor
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 6
        anchors.rightMargin: 8
        spacing: 6

        CheckBox {
            id: check

            Accessible.name: qsTr("Complete %1").arg(row.title)
            onToggled: {
                if (checked)
                    row.ticked(row.taskId)
            }
        }

        Text {
            Layout.fillWidth: true
            text: row.title
            elide: Text.ElideRight
            textFormat: Text.PlainText
            color: row.settings.popupTextColor
            font: row.settings.popupFont
        }

        Text {
            visible: row.recurring
            text: row.settings.icons.recurring
            textFormat: Text.PlainText
            color: row.settings.popupSecondaryTextColor
            font.family: row.settings.popupIconFont.family
            font.pixelSize: 12
            Accessible.name: qsTr("Repeats")
        }

        Text {
            visible: row.dueText !== ""
            text: row.dueText
            textFormat: Text.PlainText
            color: row.settings.popupSecondaryTextColor
            font: row.settings.popupSmallFont
        }
    }
}
