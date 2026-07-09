import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Common
import qs.Widgets
import qs.Modules.Plugins

// Minimal, deterministic demo of the DankListView 0ms-transition bug and the proposed fix.
//
// Both panes are the SAME DankListView over the SAME static ScriptModel and delegate.
//   - "Base" leaves the transitions at the shipped ListViewTransitions.* defaults.
//   - "Proposed fix" nulls them when the effective duration truncates to 0ms - the exact
//     gate this PR adds to ListViewTransitions.
// At animation speed None/1ms/2ms the transitions are 0ms: Base leaves stale rows and gaps
// while filtering, the fixed pane stays clean. At >= 3ms both animate and both are fine.
PluginComponent {
    id: root

    popoutWidth: 760
    popoutHeight: 600

    // Static, deterministic dataset (~240 rows). No randomness so it reproduces identically.
    function buildRows() {
        const names = ["systemd", "dbus-broker", "brave", "firefox", "gnome-shell", "pipewire", "wireplumber", "NetworkManager", "rclone", "teamviewerd", "python3", "zsh", "qs", "ghostty", "p11-kit-remote", "gvfs-udisks2-volume-monitor", "AdGuardHome", "dgop", "niri", "polkitd", "systemd-journald", "systemd-logind", "systemd-udevd", "systemd-oomd", "pcscd", "firewalld", "chronyd", "sshd", "cupsd", "bluetoothd"];
        const arr = [];
        for (let i = 0; i < 240; i++) {
            arr.push({
                "id": i,
                "name": names[i % names.length] + "-" + i,
                "mem": ((i * 37) % 900) + 10,
                "pid": 1000 + i * 7
            });
        }
        return arr;
    }
    readonly property var allRows: root.buildRows()

    horizontalBarPill: Component {
        Row {
            spacing: Theme.spacingXS
            DankIcon {
                anchors.verticalCenter: parent.verticalCenter
                name: "bug_report"
                color: Theme.surfaceVariantText
                size: root.iconSize
            }
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: "Repro"
                color: Theme.surfaceText
                font.pixelSize: Theme.fontSizeSmall
            }
        }
    }

    verticalBarPill: Component {
        DankIcon {
            anchors.horizontalCenter: parent.horizontalCenter
            name: "bug_report"
            color: Theme.surfaceVariantText
            size: root.iconSize
        }
    }

    popoutContent: Component {
        Item {
            id: pop
            implicitWidth: root.popoutWidth
            implicitHeight: root.popoutHeight

            property string searchText: ""
            property bool stress: false

            // The exact gate this PR adds: transitions run only when the shortest
            // sub-duration (base * 0.4) truncates to >= 1ms.
            readonly property int baseDuration: Theme.currentAnimationBaseDuration
            readonly property int removeDuration: Math.floor(baseDuration * 0.4)
            readonly property bool fixEnabled: removeDuration >= 1

            function computeFiltered(q) {
                if (!q || q.length === 0)
                    return root.allRows;
                const s = q.toLowerCase();
                return root.allRows.filter(r => r.name.toLowerCase().indexOf(s) !== -1);
            }
            readonly property var filtered: pop.computeFiltered(pop.searchText)

            // Auto-stress: flip the filter between two disjoint match sets to force
            // continuous add/remove/displaced churn without needing to hand-type fast.
            Timer {
                running: pop.stress
                interval: 140
                repeat: true
                property bool flip: false
                onTriggered: {
                    flip = !flip;
                    searchField.text = flip ? "systemd" : "gvfs";
                }
            }

            Component {
                id: rowDelegate
                Rectangle {
                    required property var modelData
                    width: ListView.view ? ListView.view.width : 0
                    height: 30
                    radius: Theme.cornerRadius
                    color: Theme.surfaceContainerHigh

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: Theme.spacingM
                        anchors.rightMargin: Theme.spacingM
                        spacing: Theme.spacingL

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width * 0.58
                            elide: Text.ElideRight
                            text: modelData ? modelData.name : ""
                            color: Theme.surfaceText
                            font.pixelSize: Theme.fontSizeSmall
                        }
                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData ? (modelData.mem + " MB") : ""
                            color: Theme.surfaceVariantText
                            font.pixelSize: Theme.fontSizeSmall
                        }
                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData ? modelData.pid : ""
                            color: Theme.surfaceVariantText
                            font.pixelSize: Theme.fontSizeSmall
                        }
                    }
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Theme.spacingL
                spacing: Theme.spacingM

                StyledText {
                    Layout.fillWidth: true
                    text: "DankListView 0ms-transition repro"
                    font.pixelSize: Theme.fontSizeLarge
                    font.weight: Font.Medium
                    color: Theme.surfaceText
                }
                StyledText {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    text: "Same data, delegate, and ScriptModel in both panes. Left = shipped transitions, right = the proposed fix (null when the effective duration is 0ms). Set animation speed to None or a Custom value of 1/2/3ms and filter, or hit Auto-stress."
                    color: Theme.surfaceVariantText
                    font.pixelSize: Theme.fontSizeSmall
                }
                StyledText {
                    Layout.fillWidth: true
                    text: "animation base " + pop.baseDuration + "ms  |  remove/add transition " + pop.removeDuration + "ms  |  fix gate: " + (pop.fixEnabled ? "runs transition" : "nulls transition")
                    color: pop.fixEnabled ? Theme.surfaceVariantText : Theme.error
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Medium
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.spacingS

                    DankTextField {
                        id: searchField
                        Layout.fillWidth: true
                        leftIconName: "search"
                        placeholderText: "Type to filter…"
                        showClearButton: true
                        onTextChanged: pop.searchText = text
                    }

                    Rectangle {
                        Layout.preferredWidth: 130
                        Layout.preferredHeight: 40
                        radius: Theme.cornerRadius
                        color: Theme.surfaceContainerHigh
                        border.width: pop.stress ? 2 : 0
                        border.color: Theme.primary

                        StyledText {
                            anchors.centerIn: parent
                            text: pop.stress ? "Stop stress" : "Auto-stress"
                            color: pop.stress ? Theme.primary : Theme.surfaceText
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.Medium
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: pop.stress = !pop.stress
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: Theme.spacingM

                    // Base pane: shipped DankListView defaults (ListViewTransitions.*).
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: Theme.cornerRadius
                        color: "transparent"
                        border.width: 1
                        border.color: pop.fixEnabled ? Theme.outlineMedium : Theme.error

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: Theme.spacingS
                            spacing: Theme.spacingXS

                            StyledText {
                                Layout.fillWidth: true
                                text: "Base - ships today  (" + pop.filtered.length + ")"
                                color: pop.fixEnabled ? Theme.surfaceText : Theme.error
                                font.weight: Font.Bold
                                font.pixelSize: Theme.fontSizeSmall
                            }
                            DankListView {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true
                                spacing: 2
                                delegate: rowDelegate
                                model: ScriptModel {
                                    values: pop.filtered
                                    objectProp: "id"
                                }
                            }
                        }
                    }

                    // Proposed fix pane: gate the transitions to null when the duration is 0ms.
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: Theme.cornerRadius
                        color: "transparent"
                        border.width: 1
                        border.color: Theme.primary

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: Theme.spacingS
                            spacing: Theme.spacingXS

                            StyledText {
                                Layout.fillWidth: true
                                text: "Proposed fix  (" + pop.filtered.length + ")"
                                color: Theme.primary
                                font.weight: Font.Bold
                                font.pixelSize: Theme.fontSizeSmall
                            }
                            DankListView {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true
                                spacing: 2
                                delegate: rowDelegate
                                add: pop.fixEnabled ? ListViewTransitions.add : null
                                remove: pop.fixEnabled ? ListViewTransitions.remove : null
                                displaced: pop.fixEnabled ? ListViewTransitions.displaced : null
                                move: pop.fixEnabled ? ListViewTransitions.move : null
                                model: ScriptModel {
                                    values: pop.filtered
                                    objectProp: "id"
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
