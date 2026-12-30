import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

PanelWindow {
	id: win
	visible: false
	implicitWidth: 500
	implicitHeight: 140
	color: "#1e1e2e"
	WlrLayershell.layer: WlrLayer.Overlay
	WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

	property string status: ""
	readonly property string idle: "⤓ Paste or drop an image, or type a command"

	onBackingWindowVisibleChanged: {
		if (backingWindowVisible)
			Qt.callLater(input.forceActiveFocus);
	}

	IpcHandler {
		target: "clip"
		function toggle(): void {
			closer.stop();
			input.clear();
			win.status = win.idle;
			win.visible = !win.visible;
		}
	}

	Timer {
		id: closer
		interval: 1500
		onTriggered: win.visible = false
	}

	Process {
		id: proc
		stderr: StdioCollector {
			id: err
		}
		onExited: code => {
			if (code === 0)
				preview.running = true;
			else if (code === 2)
				win.status = "✗ No PNG image in clipboard";
			else
				win.status = "✗ " + (err.text.trim() || "Failed");
		}
	}

	Process {
		id: preview
		command: ["wl-paste", "-n"]
		stdout: StdioCollector {
			onStreamFinished: {
				win.status = text ? "✓ Copied: " + text : "✗ Nothing to copy";
				closer.restart();
			}
		}
	}

	function run(args) {
		if (proc.running)
			return;
		closer.stop();
		win.status = "Working…";
		proc.command = [Quickshell.env("HOME") + "/.local/bin/barbtils", "clip"].concat(args);
		proc.running = true;
	}

	TextField {
		id: input
		focus: true
		anchors {
			left: parent.left
			right: parent.right
			top: parent.top
		}
		height: 48
		placeholderText: "Type a command and press Enter"
		Keys.onEscapePressed: win.visible = false
		Keys.onPressed: e => {
			if (e.matches(StandardKey.Paste) && !input.canPaste) {
				e.accepted = true;
				win.run(["ocr"]);
			}
		}
		onAccepted: if (text.trim())
			win.run(["run", text])
	}

	Text {
		anchors {
			fill: parent
			topMargin: 56
			margins: 8
		}
		color: "white"
		text: drop.containsDrag ? "Release to read" : win.status
		textFormat: Text.PlainText
		wrapMode: Text.Wrap
		elide: Text.ElideRight
		horizontalAlignment: Text.AlignHCenter
		verticalAlignment: Text.AlignVCenter
	}

	DropArea {
		id: drop
		anchors.fill: parent
		onDropped: d => {
			if (d.hasUrls && d.urls[0].toString().startsWith("file://"))
				win.run(["file", decodeURIComponent(d.urls[0].toString().slice(7))]);
			else if (d.hasText)
				input.text = d.text;
		}
	}
}
