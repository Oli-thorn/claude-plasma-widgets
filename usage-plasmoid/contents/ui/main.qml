import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami
import "usage.js" as Usage

PlasmoidItem {
    id: root

    property var hist: []
    property real lastSeen: 0
    property real now: Date.now() / 1000
    readonly property bool stale: now - lastSeen > 600   // no Claude window has reported for 10 min

    readonly property var bars: [
        Object.assign({ label: "5h", name: "5-hour" }, Usage.bar(hist, "h5", "r5", 1800, now)),
        Object.assign({ label: "7d", name: "Weekly" }, Usage.bar(hist, "d7", "r7", 86400, now))
    ]

    function colorFor(p) {
        return p < 80 ? Kirigami.Theme.positiveTextColor
             : p < 90 ? Kirigami.Theme.neutralTextColor
             : Kirigami.Theme.negativeTextColor;
    }

    readonly property string readCmd:
        "d=\"$HOME/.cache/claude-widget\"; tail -n 3000 \"$d/usage.jsonl\" 2>/dev/null; echo '@@SEEN@@'; stat -c %Y \"$d/usage.last\" 2>/dev/null"

    P5Support.DataSource {
        id: reader
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source);
            const parts = (data["stdout"] || "").split("@@SEEN@@");
            root.hist = Usage.parse(parts[0]);
            root.lastSeen = parseInt(parts[1]) || 0;
            root.now = Date.now() / 1000;
        }
    }

    Timer {
        interval: 30000; repeat: true; running: true; triggeredOnStart: true
        onTriggered: reader.connectSource(root.readCmd)
    }

    toolTipMainText: "Claude Usage"
    toolTipSubText: hist.length
        ? bars.map(b => b.name + ": " + Math.round(b.p) + "% · " + b.eta).join("\n")
        : "No usage data yet"

    preferredRepresentation: compactRepresentation

    compactRepresentation: MouseArea {
        id: compact
        Layout.minimumWidth: col.implicitWidth
        Layout.preferredWidth: col.implicitWidth
        Layout.fillHeight: true
        onClicked: root.expanded = !root.expanded

        ColumnLayout {
            id: col
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1
            opacity: root.stale ? 0.6 : 1

            Repeater {
                model: root.bars
                delegate: RowLayout {
                    required property var modelData
                    spacing: Kirigami.Units.smallSpacing

                    PlasmaComponents.Label {
                        text: modelData.label
                        font: Kirigami.Theme.smallFont
                    }
                    Rectangle {   // track
                        Layout.preferredWidth: Kirigami.Units.gridUnit * 4
                        Layout.preferredHeight: Math.max(4, Math.round(compact.height / 6))
                        radius: height / 2
                        color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.15)
                        Rectangle {   // fill
                            width: parent.width * Math.min(100, modelData.p) / 100
                            height: parent.height
                            radius: parent.radius
                            color: root.colorFor(modelData.p)
                        }
                    }
                    PlasmaComponents.Label {
                        text: modelData.eta
                        font: Kirigami.Theme.smallFont
                        Layout.preferredWidth: Kirigami.Units.gridUnit * 3
                    }
                }
            }
        }
    }

    fullRepresentation: ColumnLayout {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 16
        spacing: Kirigami.Units.largeSpacing

        Kirigami.Heading { level: 4; text: "Claude usage" }

        PlasmaComponents.Label {
            visible: root.hist.length === 0
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            opacity: 0.7
            text: "No data yet. It appears once Claude Code has talked to the server (Claude.ai subscription only)."
        }

        Repeater {
            model: root.hist.length ? root.bars : []
            delegate: ColumnLayout {
                required property var modelData
                spacing: 0
                PlasmaComponents.Label {
                    text: modelData.name + ": " + Math.round(modelData.p) + "%"
                    font.bold: true
                    color: root.colorFor(modelData.p)
                }
                PlasmaComponents.Label {
                    text: (modelData.reset
                           ? "Resets in " + Usage.dur(modelData.reset - root.now) + " ("
                             + new Date(modelData.reset * 1000).toLocaleString(Qt.locale(), "ddd HH:mm") + ")"
                           : "Reset time unknown")
                          + "  ·  runs out: " + ({ ok: "not before reset", "—": "not climbing", full: "now" }[modelData.eta] || "in " + modelData.eta)
                }
            }
        }

        PlasmaComponents.Label {
            visible: root.hist.length > 0
            opacity: 0.6
            font: Kirigami.Theme.smallFont
            text: "Last update " + Usage.dur(root.now - root.lastSeen) + " ago" + (root.stale ? " (no Claude window open)" : "")
        }
        Item { Layout.fillHeight: true }
    }
}
