import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami
import "verbs.js" as Verbs

PlasmoidItem {
    id: root

    readonly property color claudeOrange: "#D97757"
    readonly property int doneSeconds: Plasmoid.configuration.doneSeconds

    // ---- data -------------------------------------------------------------
    property var sessions: []          // [{id, state, detail, since, updated, project, cwd, seq}]
    property real now: Date.now() / 1000
    property var primary: null
    property var crabs: []             // taskbar crabs: live sessions + recently closed ones playing their death
    property var dying: ({})           // id -> time it vanished
    readonly property int deathSeconds: 5
    property string verb: Verbs.pick()
    property string verbKey: ""

    // Reads the state file plus the list of live `claude` PIDs (to drop sessions that crashed).
    readonly property string readCmd:
        "cat \"$HOME/.cache/claude-widget/state.json\" 2>/dev/null; echo '@@ALIVE@@'; pgrep -x claude"

    P5Support.DataSource {
        id: reader
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source);
            root.ingest(data["stdout"] || "");
        }
    }

    Timer {
        interval: 700; repeat: true; running: true; triggeredOnStart: true
        onTriggered: {
            root.now = Date.now() / 1000;
            reader.connectSource(root.readCmd);
        }
    }

    function ingest(out) {
        const parts = out.split("@@ALIVE@@");
        const alive = (parts[1] || "").split(/\s+/).filter(s => s.length);
        let obj = {};
        try { obj = JSON.parse(parts[0]) || {}; } catch (e) { obj = {}; }
        const list = [];
        const sess = obj.sessions || {};
        for (const id in sess) {
            const s = sess[id];
            if (s.pid && alive.indexOf(String(s.pid)) < 0) continue;   // process gone
            s.id = id;
            list.push(s);
        }
        // Anyone needing input wins; otherwise most recently updated.
        list.sort((a, b) => ((b.state === "input") - (a.state === "input")) || (b.updated - a.updated));
        // Sessions that just vanished (terminal closed / exited) stay a few seconds to play their death.
        const t = Date.now() / 1000, ids = {};
        list.forEach(s => ids[s.id] = true);
        sessions.forEach(s => { if (!ids[s.id] && !dying[s.id]) dying[s.id] = t; });
        for (const id in dying) if (ids[id] || t - dying[id] > deathSeconds) delete dying[id];
        crabs = list.concat(Object.keys(dying).map(id => ({ id: id, state: "dead" })))
                    .sort((a, b) => a.id < b.id ? -1 : 1);   // stable order so crabs don't swap places

        sessions = list;
        primary = list.length ? list[0] : null;

        // New spinner verb every time Claude moves on to a new step.
        if (primary && primary.state === "working") {
            const key = primary.id + ":" + primary.seq;
            if (key !== verbKey) { verbKey = key; verb = Verbs.pick(); }
        }
    }

    // Effective state: "done" decays to "idle" after a while.
    function effState(s) {
        if (!s) return "offline";
        if (s.state === "dead") return "dead";
        if (s.state === "done" && now - s.since > doneSeconds) return "idle";
        return s.state;
    }

    function stateText(s, withVerb) {
        switch (effState(s)) {
        case "working": {
            const v = withVerb ? verb : "Working…";
            return (Plasmoid.configuration.showDetail && s.detail) ? v + " · " + s.detail : v;
        }
        case "input":   return "⚠ " + (s.detail || "Needs your input");
        case "testing": return "Running tests…";
        case "done":    return "Done ✓";
        case "idle":    return "Idle";
        default:        return "No Claude session";
        }
    }

    function ago(t) {
        const d = Math.max(0, Math.floor(now - t));
        if (d < 60) return d + "s";
        if (d < 3600) return Math.floor(d / 60) + "m " + (d % 60) + "s";
        return Math.floor(d / 3600) + "h " + Math.floor((d % 3600) / 60) + "m";
    }

    readonly property string mood: effState(primary)
    readonly property string line: stateText(primary, true) + (sessions.length > 1 ? "  (+" + (sessions.length - 1) + ")" : "")

    Plasmoid.status: mood === "input" ? PlasmaCore.Types.NeedsAttentionStatus : PlasmaCore.Types.ActiveStatus
    toolTipMainText: "Claude Code"
    toolTipSubText: primary ? primary.project + " — " + stateText(primary, true) : "No active session"

    // ---- taskbar ------------------------------------------------------------
    preferredRepresentation: compactRepresentation

    compactRepresentation: MouseArea {
        id: compact
        readonly property int fixedText: Plasmoid.configuration.textWidth
        Layout.minimumWidth: row.implicitWidth
        Layout.preferredWidth: row.implicitWidth
        Layout.maximumWidth: row.implicitWidth
        Layout.fillHeight: true
        hoverEnabled: true
        onClicked: root.expanded = !root.expanded

        RowLayout {
            id: row
            anchors.verticalCenter: parent.verticalCenter
            height: parent.height
            spacing: Kirigami.Units.smallSpacing

            // One crab per session. Model is a count, not the array: an array model would
            // rebuild crabs (and reset their animations) every poll.
            Repeater {
                model: Math.max(1, root.crabs.length)
                delegate: Crab {
                    required property int index
                    mood: root.effState(root.crabs[index])
                    color: root.claudeOrange
                    Layout.preferredHeight: Math.round(compact.height * Plasmoid.configuration.spriteScale / 100)
                    Layout.preferredWidth: implicitWidth
                    Layout.alignment: Qt.AlignVCenter
                }
            }

            PlasmaComponents.Label {
                id: label
                text: root.line
                elide: Text.ElideRight
                maximumLineCount: 1
                font.pointSize: Plasmoid.configuration.fontSize > 0
                                ? Plasmoid.configuration.fontSize : Kirigami.Theme.defaultFont.pointSize
                font.bold: root.mood === "input"
                color: root.mood === "input" ? root.claudeOrange : Kirigami.Theme.textColor
                opacity: root.mood === "idle" || root.mood === "offline" ? 0.6 : 1
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: compact.fixedText > 0 ? compact.fixedText : implicitWidth
                Layout.maximumWidth: compact.fixedText > 0 ? compact.fixedText : 600
            }
        }
    }

    // ---- popup ----------------------------------------------------------------
    fullRepresentation: ColumnLayout {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 18
        Layout.minimumHeight: Kirigami.Units.gridUnit * 6
        spacing: Kirigami.Units.largeSpacing

        Kirigami.Heading {
            level: 4
            text: root.sessions.length === 1 ? "1 Claude session" : root.sessions.length + " Claude sessions"
        }

        PlasmaComponents.Label {
            visible: root.sessions.length === 0
            text: "Nothing running. Start `claude` in a terminal."
            opacity: 0.7
        }

        Repeater {
            model: root.sessions
            delegate: RowLayout {
                required property var modelData
                Layout.fillWidth: true
                spacing: Kirigami.Units.largeSpacing

                Crab {
                    mood: root.effState(modelData)
                    color: root.claudeOrange
                    Layout.preferredHeight: Kirigami.Units.gridUnit * 2
                    Layout.preferredWidth: implicitWidth
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    PlasmaComponents.Label {
                        text: modelData.project || "(unknown project)"
                        font.bold: true
                    }
                    PlasmaComponents.Label {
                        Layout.fillWidth: true
                        text: root.stateText(modelData, modelData === root.primary) + "  ·  for " + root.ago(modelData.since)
                        color: root.effState(modelData) === "input" ? root.claudeOrange : Kirigami.Theme.textColor
                        elide: Text.ElideRight
                    }
                    PlasmaComponents.Label {
                        Layout.fillWidth: true
                        text: modelData.cwd || ""
                        font: Kirigami.Theme.smallFont
                        opacity: 0.6
                        elide: Text.ElideMiddle
                    }
                }
            }
        }
        Item { Layout.fillHeight: true }
    }
}
