// Cockpit popout: header + rail + search bar + thread list + refresh + footer.
// Receives the Notmuch service as a property (data → view; the QML never calls notmuch itself).
//
// `ComponentBehavior: Bound`: every delegate in this file already declares its model roles
// as `required property`, so the pragma changes nothing for them — it only makes the
// capture of the outer ids from inside the delegates explicit.
pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Modules.Plugins
import "../model/format.js" as Format

PopoutComponent {
    id: cockpit

    property var notmuch: null
    property int viewHeight: 520
    // Clock driving the « il y a N min » display refresh.
    property double now: Date.now()

    headerText: "ASTROPATH"
    detailsText: {
        if (!notmuch)
            return "";
        if (notmuch.status === "querying")
            return "synchro…";
        if (notmuch.status === "error")
            return "erreur de synchro";
        var rel = Format.relativeTime(notmuch.lastSyncAt, cockpit.now);
        return rel ? "à jour · " + rel : "à jour";
    }
    showCloseButton: true

    Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: cockpit.now = Date.now()
    }

    Item {
        width: parent.width
        height: cockpit.viewHeight - cockpit.headerHeight - cockpit.detailsHeight - Theme.spacingXL

        // Left rail: saved searches (full height).
        SavedSearchRail {
            id: rail
            anchors.top: parent.top
            anchors.bottom: hints.top
            anchors.left: parent.left
            anchors.bottomMargin: Theme.spacingS
            width: 172
            notmuch: cockpit.notmuch
        }

        // Top bar (main area): search + refresh.
        Item {
            id: topbar
            anchors.top: parent.top
            anchors.left: rail.right
            anchors.right: parent.right
            anchors.leftMargin: Theme.spacingM
            height: 36

            StyledRect {
                id: refresh
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: 32
                height: 32
                radius: Theme.cornerRadius
                color: refreshArea.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh

                DIcon {
                    anchors.centerIn: parent
                    name: "refresh"
                    size: Theme.fontSizeLarge
                    color: Theme.surfaceText
                }

                MouseArea {
                    id: refreshArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (cockpit.notmuch)
                        cockpit.notmuch.refresh()
                }
            }

            SearchBar {
                anchors.left: parent.left
                anchors.right: refresh.left
                anchors.verticalCenter: parent.verticalCenter
                anchors.rightMargin: Theme.spacingS
                notmuch: cockpit.notmuch
            }
        }

        // Thread list for the current query. Keyboard navigation j/k/⏎/e/#.
        DListView {
            id: list
            anchors.top: topbar.bottom
            anchors.bottom: hints.top
            anchors.left: rail.right
            anchors.right: parent.right
            anchors.leftMargin: Theme.spacingM
            anchors.topMargin: Theme.spacingS
            anchors.bottomMargin: Theme.spacingS
            clip: true
            spacing: Theme.spacingXS
            focus: true
            model: cockpit.notmuch ? cockpit.notmuch.threads : []
            delegate: ThreadRow {
                notmuch: cockpit.notmuch
            }

            // The list takes keyboard focus when the popout opens.
            Component.onCompleted: list.forceActiveFocus()

            Keys.onPressed: event => {
                if (list.count === 0 || !cockpit.notmuch)
                    return;
                const i = list.currentIndex;
                const t = cockpit.notmuch.threads[i];
                const k = event.text;
                if (k === "j") {
                    list.currentIndex = Math.min(list.count - 1, i + 1);
                    event.accepted = true;
                } else if (k === "k") {
                    list.currentIndex = Math.max(0, i - 1);
                    event.accepted = true;
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    if (t)
                        cockpit.notmuch.open(t.id);
                    event.accepted = true;
                } else if (k === "e") {
                    if (t)
                        cockpit.notmuch.archive(t.id);
                    event.accepted = true;
                } else if (k === "#") {
                    if (t)
                        cockpit.notmuch.trash(t.id);
                    event.accepted = true;
                }
            }
        }

        // Footer: keyboard shortcut hints.
        Row {
            id: hints
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            spacing: Theme.spacingM

            KeyHint {
                keyName: "j/k"
                action: "parcourir"
            }
            KeyHint {
                keyName: "⏎"
                action: "ouvrir"
            }
            KeyHint {
                keyName: "e"
                action: "archiver"
            }
            KeyHint {
                keyName: "#"
                action: "supprimer"
            }
        }
    }
}
