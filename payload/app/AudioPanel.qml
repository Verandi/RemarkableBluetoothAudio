// Volume and test sound, at the bottom of the Bluetooth page in Settings.
import QtQuick
import net.asivery.CommandExecutor 1.0

Item {
    id: panel
    property string program: decodeURIComponent(String(Qt.resolvedUrl("btaudio")).replace("file://", ""))
    property bool present: false        // headphones or speakers connected
    property bool ready: false          // audio channel open
    property string device: ""
    property int volume: 0
    property bool testing: false
    property string message: ""
    property var queue: []

    property string lang: "en"
    readonly property var words: ({
        en: { sent: "Sound sent", none: "No headphones connected", failed: "It didn't work: disconnect the headphones and connect them again", playing: "Playing…", test: "Test sound" },
        it: { sent: "Suono inviato", none: "Nessuna cuffia collegata", failed: "Non riuscita: scollega e ricollega le cuffie", playing: "In riproduzione…", test: "Suono di prova" }
    })
    readonly property var tr_: words[lang] || words.en

    height: 430
    visible: present

    function send(args) {
        if (runner.running) { queue = queue.concat([args]); return; }
        runner.arguments = args;
        runner.startCommand();
    }
    function parse(line) {
        line = String(line).trim();
        if (line.indexOf("play=") === 0) {
            var r = line.substring(5);
            message = r === "ok" ? tr_.sent : r === "nodevice" ? tr_.none : r === "stopped" ? "" : tr_.failed;
        } else if (line.indexOf("on=") === 0) {
            var n = line.match(/;name=(.*)$/), v = line.match(/;vol=(\d+)/), l = line.match(/;lang=([a-z]+)/);
            if (l) lang = l[1];
            present = !!n; ready = line.indexOf(";ready=1") > 0;
            device = n ? n[1] : "";
            if (v && ready) volume = parseInt(v[1]);
            if (!n) message = "";
        }
    }
    AsyncCommandExecutor {
        id: runner
        command: panel.program
        onStdOutAvailable: (output) => { String(output).split("\n").forEach(panel.parse); }
        onRunningChanged: if (!running) next.restart()
    }
    Timer {
        id: next; interval: 50
        onTriggered: {
            if (runner.arguments[0] === "test") panel.testing = false;
            if (panel.queue.length) { var q = panel.queue.slice(), a = q.shift(); panel.queue = q; panel.send(a); }
        }
    }
    Timer { interval: 4000; repeat: true; running: true; triggeredOnStart: true; onTriggered: if (!runner.running) panel.send(["status"]) }

    component Btn: Rectangle {
        property alias label: t.text
        property bool on: true
        signal tapped()
        height: 88; radius: 12; border.width: 3; color: "white"
        border.color: on ? "black" : "#999999"
        Text { id: t; anchors.centerIn: parent; font.pixelSize: 32; color: parent.border.color }
        MouseArea { anchors.fill: parent; enabled: parent.on; onClicked: parent.tapped() }
    }

    Rectangle { anchors.fill: parent; color: "white" }
    MouseArea { anchors.fill: parent }
    Rectangle { width: parent.width; height: 3; color: "black" }
    Text {
        id: head
        anchors { top: parent.top; topMargin: 30; left: parent.left; right: parent.right }
        text: "Audio: " + panel.device; textFormat: Text.PlainText
        font.pixelSize: 38; font.bold: true; elide: Text.ElideRight
    }
    Row {
        id: vol
        anchors { top: head.bottom; topMargin: 28; left: parent.left }
        spacing: 24
        Btn { width: 110; label: "−"; on: panel.ready && panel.volume > 0; onTapped: panel.send(["vol", "down"]) }
        Text { width: 270; height: 88; text: panel.ready ? "Volume " + panel.volume + "%" : "Volume –"; font.pixelSize: 34; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
        Btn { width: 110; label: "+"; on: panel.ready && panel.volume < 100; onTapped: panel.send(["vol", "up"]) }
    }
    Btn {
        id: test
        anchors { top: vol.bottom; topMargin: 28; left: parent.left }
        width: 538; on: !panel.testing
        label: panel.testing ? panel.tr_.playing : panel.tr_.test
        onTapped: { panel.testing = true; panel.message = ""; panel.send(["test"]); }
    }
    Text {
        anchors { top: test.bottom; topMargin: 18; left: parent.left; right: parent.right }
        text: panel.message; font.pixelSize: 28; elide: Text.ElideRight
    }
}
