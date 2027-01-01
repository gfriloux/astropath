// Category settings (DMS's PluginSettings): AMENDS auto-discovery, it no longer creates.
// The rail's categories derive from notmuch tags (see DESIGN inv. 3). Here we list the
// database's tags (state tags excluded) with hide/rename/recolor → persisted into
// pluginData.tagOverrides; and the COMPOSED searches (multi-tag) → pluginData.customSearches.
//
// `ComponentBehavior: Bound`: every delegate in this file already declares its model roles
// as `required property`, so the pragma changes nothing for them — it only makes the
// capture of the outer ids from inside the delegates explicit.
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io
import qs.Common
import qs.DCommon.Widgets
import "../query/queries.js" as Queries
import "../model/threads.js" as Model
import "../model/overrides.js" as Ov

Column {
    id: editor

    // Catppuccin Mocha palette (accents) offered for the color dots.
    readonly property var palette: ["#cba6f7", "#b4befe", "#89b4fa", "#94e2d5", "#a6e3a1", "#f9e2af", "#fab387", "#f38ba8"]
    property var discoveredTags: []
    property var overrides: [] // [{tag, label?, color?, hidden?}]
    property var customs: []    // [{key, label, query, color}]

    width: parent.width
    spacing: Theme.spacingM

    Component.onCompleted: {
        load();
        tagsProc.running = true;
    }

    function findSettings() {
        let it = parent;
        while (it) {
            // Duck-typed on purpose: the enclosing PluginSettings is found by what it can
            // do, so qmllint, which only sees an Item here, cannot know these two members.
            // qmllint disable missing-property
            if (it.saveValue !== undefined && it.loadValue !== undefined)
                // qmllint enable missing-property
                return it;
            it = it.parent;
        }
        return null;
    }
    function load() {
        const s = findSettings();
        if (!s)
            return;
        overrides = s.loadValue("tagOverrides", []);
        customs = s.loadValue("customSearches", []);
    }
    function overrideFor(tag) {
        return Ov.overrideFor(overrides, tag);
    }
    // Merge/prune lives in overrides.js (pure, unit-tested); here we only persist.
    function patchOverride(tag, patch) {
        const a = Ov.patchOverride(overrides, tag, patch);
        overrides = a;
        const s = findSettings();
        if (s)
            s.saveValue("tagOverrides", a);
    }
    function addCustom(obj) {
        customs = customs.concat([obj]);
        const s = findSettings();
        if (s)
            s.saveValue("customSearches", customs);
    }
    function removeCustomAt(i) {
        let a = customs.slice();
        a.splice(i, 1);
        customs = a;
        const s = findSettings();
        if (s)
            s.saveValue("customSearches", customs);
    }

    Process {
        id: tagsProc
        command: ["notmuch"].concat(Queries.tags())
        running: false
        stdout: StdioCollector {
            onStreamFinished: editor.discoveredTags = Model.parseTags(text).filter(function (t) {
                return Model.DEFAULT_TAG_BLOCKLIST.indexOf(t) === -1;
            })
        }
    }

    // --- Auto-discovered categories ------------------------------------------
    StyledText {
        text: "Catégories"
        font.pixelSize: Theme.fontSizeMedium
        font.weight: Font.Medium
        color: Theme.surfaceText
    }
    StyledText {
        width: parent.width
        wrapMode: Text.WordWrap
        text: "Auto-découvertes depuis tes tags notmuch. Tu peux masquer, renommer ou recolorer. Les tags d'état (unread, attachment…) sont exclus."
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
    }

    Repeater {
        model: editor.discoveredTags

        Row {
            id: tagRow

            required property string modelData
            required property int index
            readonly property var ov: editor.overrideFor(modelData)
            readonly property bool hidden: ov ? ov.hidden === true : false
            readonly property string effColor: (ov && ov.color) ? ov.color : Model.colorForTag(modelData)

            width: parent.width
            spacing: Theme.spacingS
            opacity: hidden ? 0.45 : 1

            Rectangle {
                width: 14
                height: 14
                radius: 7
                anchors.verticalCenter: parent.verticalCenter
                color: tagRow.effColor
            }
            StyledText {
                width: 90
                anchors.verticalCenter: parent.verticalCenter
                text: tagRow.modelData
                font.pixelSize: Theme.fontSizeMedium
                color: Theme.surfaceText
                elide: Text.ElideRight
            }
            DTextField {
                width: 120
                anchors.verticalCenter: parent.verticalCenter
                text: (tagRow.ov && tagRow.ov.label) ? tagRow.ov.label : ""
                placeholderText: tagRow.modelData
                onEditingFinished: editor.patchOverride(tagRow.modelData, {
                    "label": text.trim()
                })
            }

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                Repeater {
                    model: editor.palette

                    Rectangle {
                        id: swatch
                        required property string modelData
                        width: 16
                        height: 16
                        radius: 8
                        color: swatch.modelData
                        border.width: tagRow.effColor === swatch.modelData ? 2 : 0
                        border.color: Theme.surfaceText

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: editor.patchOverride(tagRow.modelData, {
                                "color": swatch.modelData
                            })
                        }
                    }
                }
            }

            DIcon {
                anchors.verticalCenter: parent.verticalCenter
                name: tagRow.hidden ? "visibility_off" : "visibility"
                size: Theme.fontSizeMedium
                color: hideArea.containsMouse ? Theme.primary : Theme.surfaceVariantText

                MouseArea {
                    id: hideArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: editor.patchOverride(tagRow.modelData, {
                        "hidden": !tagRow.hidden
                    })
                }
            }
        }
    }

    // --- Composed searches ----------------------------------------------------
    StyledText {
        text: "Recherches composées"
        font.pixelSize: Theme.fontSizeMedium
        font.weight: Font.Medium
        color: Theme.surfaceText
    }
    StyledText {
        width: parent.width
        wrapMode: Text.WordWrap
        text: "Requêtes notmuch multi-tags (ex. « tag:boulot and tag:unread ») que l'auto-découverte ne génère pas."
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
    }

    Repeater {
        model: editor.customs

        Row {
            id: customRow

            required property var modelData
            required property int index

            width: parent.width
            spacing: Theme.spacingS

            StyledText {
                width: 110
                anchors.verticalCenter: parent.verticalCenter
                text: customRow.modelData.label
                font.pixelSize: Theme.fontSizeMedium
                color: Theme.surfaceText
                elide: Text.ElideRight
            }
            StyledText {
                width: 180
                anchors.verticalCenter: parent.verticalCenter
                text: customRow.modelData.query
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
                elide: Text.ElideRight
            }
            DIcon {
                anchors.verticalCenter: parent.verticalCenter
                name: "delete"
                size: Theme.fontSizeMedium
                color: delArea.containsMouse ? Theme.error : Theme.surfaceVariantText

                MouseArea {
                    id: delArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: editor.removeCustomAt(customRow.index)
                }
            }
        }
    }

    Row {
        width: parent.width
        spacing: Theme.spacingS

        DTextField {
            id: labelField
            width: 110
            placeholderText: "Libellé"
        }
        DTextField {
            id: queryField
            width: 180
            placeholderText: "tag:a and tag:b"
        }
        DButton {
            text: "Add"
            onClicked: {
                const l = labelField.text.trim();
                const q = queryField.text.trim();
                if (l === "" || q === "")
                    return;
                // Keys already in play: every discovered tag (including the ones hidden
                // by an override — hiding is reversible), the existing customs, and the
                // state tags — the pinned universals (inbox/flagged/spam) take their keys
                // from that list and never show up in discoveredTags.
                const taken = editor.discoveredTags.concat(Model.DEFAULT_TAG_BLOCKLIST).concat(editor.customs.map(function (c) {
                    return c.key;
                }));
                editor.addCustom({
                    "key": Ov.uniqueKey(l, taken),
                    "label": l,
                    "query": q,
                    "color": editor.palette[editor.customs.length % editor.palette.length]
                });
                labelField.text = "";
                queryField.text = "";
            }
        }
    }
}
