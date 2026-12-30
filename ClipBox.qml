import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// add your own import for ShellState here, if it needs one

PanelWindow {
	id: win
	visible: false
	implicitWidth: 520
	implicitHeight: 220
	color: "transparent"
	WlrLayershell.layer: WlrLayer.Overlay
	WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

	// Theme (matugen)
	readonly property color surface: Colors.md3.surface_container_low
	readonly property color container: Colors.md3.surface_container_high
	readonly property color onSurfaceColor: Colors.md3.on_surface
	readonly property color muted: Colors.md3.on_surface_variant
	readonly property color outline: Colors.md3.outline_variant
	readonly property color primary: Colors.md3.primary
	readonly property color error: Colors.md3.error

	property string mode: "idle" // idle, busy, ok, error
	property string status: ""
	readonly property bool dragging: drop.containsDrag
	readonly property color accent: mode === "error" ? error : (dragging || mode !== "idle") ? primary : muted

	onBackingWindowVisibleChanged: {
		if (!backingWindowVisible)
			return;
		Qt.callLater(input.forceActiveFocus);
		appear.restart();
	}

	function setStatus(newMode, message) {
		mode = newMode;
		status = message;
	}

	function run(args) {
		if (proc.running)
			return;
		closer.stop();
		setStatus("busy", "Working…");
		proc.command = [Quickshell.env("HOME") + "/.local/bin/barbtils", "clip"].concat(args);
		proc.running = true;
	}

	IpcHandler {
		target: "clip"
		function toggle(): void {
			closer.stop();
			input.clear();
			if (!proc.running)
				win.setStatus("idle", "Drop an image, or press Enter to use clipboard");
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
				win.setStatus("error", "No PNG image in clipboard");
			else
				win.setStatus("error", err.text.trim().replace(/^Error: /, "") || "Something went wrong");
		}
	}

	Process {
		id: preview
		command: ["wl-paste", "-n"]
		stdout: StdioCollector {
			onStreamFinished: {
				if (text)
					win.setStatus("ok", "Copied: " + text);
				else
					win.setStatus("error", "Nothing to copy");
				closer.restart();
			}
		}
	}

	Rectangle {
		id: card
		anchors.fill: parent
		radius: 28
		color: win.surface
		border.color: win.outline

		NumberAnimation {
			id: appear
			target: card
			property: "opacity"
			from: 0
			to: 1
			duration: 150
		}

		TextField {
			id: input
			focus: true
			anchors {
				left: parent.left
				right: parent.right
				top: parent.top
				margins: 16
			}
			height: 48
			leftPadding: 20
			rightPadding: 20
			verticalAlignment: TextInput.AlignVCenter
			color: win.onSurfaceColor
			placeholderText: "Type a command"
			placeholderTextColor: win.muted
			selectionColor: win.primary
			selectedTextColor: win.surface

			background: Rectangle {
				radius: height / 2
				color: win.container
				border.width: input.activeFocus ? 2 : 0
				border.color: win.primary
			}

			Keys.onEscapePressed: win.visible = false
			Keys.onPressed: e => {
				if (e.matches(StandardKey.Paste) && !input.canPaste) {
					e.accepted = true;
					win.run(["ocr"]);
				}
			}
			onAccepted: {
				if (text.trim())
					win.run(["run", text]);
				else if (input.canPaste)
					input.paste();
				else
					win.run(["ocr"]);
			}
		}

		Rectangle {
			anchors {
				left: parent.left
				right: parent.right
				top: input.bottom
				bottom: parent.bottom
				margins: 16
				topMargin: 12
			}
			radius: 20
			color: win.dragging ? Qt.alpha(win.primary, 0.12) : win.container
			border.width: win.dragging || win.mode === "error" ? 2 : 1
			border.color: win.dragging || win.mode === "error" ? win.accent : win.outline
			Behavior on color {
				ColorAnimation {
					duration: 150
				}
			}

			Column {
				anchors.centerIn: parent
				width: parent.width - 32
				spacing: 6

				Text {
					id: icon
					anchors.horizontalCenter: parent.horizontalCenter
					font.family: "Material Symbols Rounded"
					font.pixelSize: 36
					color: win.accent
					text: win.dragging ? "file_download" : win.mode === "busy" ? "progress_activity" : win.mode === "ok" ? "check_circle" : win.mode === "error" ? "error" : "add_photo_alternate"

					RotationAnimation on rotation {
						running: win.mode === "busy" && win.visible
						from: 0
						to: 360
						duration: 900
						loops: Animation.Infinite
						onRunningChanged: if (!running)
							icon.rotation = 0
					}
				}

				Text {
					width: parent.width
					text: win.dragging ? "Release to read" : win.status
					textFormat: Text.PlainText
					color: win.mode === "error" ? win.error : win.onSurfaceColor
					font.pixelSize: 13
					wrapMode: Text.Wrap
					maximumLineCount: 3
					elide: Text.ElideRight
					horizontalAlignment: Text.AlignHCenter
				}
			}
		}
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
