import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs

PanelWindow {
	id: win
	property bool open: false
	// Expanded view shows ~/Downloads (read-only) instead of the shelf items.
	property bool showDownloads: false
	readonly property string downloadsDir: Quickshell.env("XDG_DOWNLOAD_DIR") || Quickshell.env("HOME") + "/Downloads"
	anchors.right: true
	exclusiveZone: 0
	WlrLayershell.layer: WlrLayer.Overlay
	implicitWidth: open ? 340 : 56
	implicitHeight: open ? 460 : 96
	color: "transparent"

	readonly property var md: Colors.md3

	WlrLayershell.keyboardFocus: shelfHover.hovered ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

	Timer {
		id: toast
		interval: 1200
	}

	function cleanup(value) {
		// only deletes images the shelf created, never your own files
		if (value.startsWith("file://" + Quickshell.statePath("paste-")))
			Quickshell.execDetached(["rm", "-f", "--", value.slice(7)]);
	}

	function removeAt(i) {
		cleanup(items.get(i).value);
		items.remove(i);
		save();
	}

	function clearAll() {
		for (let i = 0; i < items.count; i++)
			cleanup(items.get(i).value);
		items.clear();
		save();
	}

	Item {
		id: keys
		focus: true
		Keys.onPressed: e => {
			if (e.matches(StandardKey.Paste)) {
				paste.running = true;
				e.accepted = true;
			} else if (e.key === Qt.Key_Escape)
				win.open = false;
		}
	}

	Process {
		id: paste
		command: ["sh", "-c", `
        types=$(wl-paste --list-types)
        if echo "$types" | grep -qx text/uri-list; then
            echo file; wl-paste --type text/uri-list
        elif echo "$types" | grep -qx image/png; then
            mkdir -p "$(dirname "$1")"
            f="$1-$(date +%s%N).png"
            wl-paste --type image/png > "$f" && printf 'file\\nfile://%s\\n' "$f"
        else
            echo text; wl-paste --no-newline --type text
        fi`, "sh", Quickshell.statePath("paste")]
		stdout: StdioCollector {
			onStreamFinished: {
				const cut = text.indexOf("\n");
				const kind = text.slice(0, cut);
				const body = text.slice(cut + 1);
				if (kind === "file")
					for (const u of body.split(/\r?\n/)) {
						if (u.startsWith("file://"))
							win.add(u, true);
					}
				else if (body.trim())
					win.add(body, false);
			}
		}
	}

	component Icon: Text {
		font.family: "Material Symbols Rounded"
		font.pixelSize: 22
		color: win.md.on_surface_variant
	}

	component IconButton: Rectangle {
		id: btn
		property alias icon: glyph.text
		signal clicked
		width: 36
		height: 36
		radius: 18
		color: hover.containsMouse ? win.md.surface_container_highest : "transparent"
		Icon {
			id: glyph
			anchors.centerIn: parent
		}
		MouseArea {
			id: hover
			anchors.fill: parent
			hoverEnabled: true
			onClicked: btn.clicked()
		}
	}

	ListModel {
		id: items
	}

	// Files directly inside the downloads folder (no subfolders, no recursion), newest first.
	// Only watches the folder while the downloads view is visible.
	FolderListModel {
		id: downloads
		folder: win.open && win.showDownloads ? "file://" + win.downloadsDir : ""
		showDirs: false
		showHidden: false
		sortField: FolderListModel.Time
	}

	FileView {
		id: store
		path: Quickshell.statePath("shelf.json")
		printErrors: false
		onLoaded: {
			items.clear();
			for (const i of JSON.parse(text() || "[]"))
				items.append(i);
		}
	}

	function save() {
		const all = [];
		for (let i = 0; i < items.count; i++)
			all.push({
				value: items.get(i).value,
				isFile: items.get(i).isFile
			});
		store.setText(JSON.stringify(all));
	}

	function add(value, isFile) {
		toast.restart();
		for (let i = 0; i < items.count; i++)
			if (items.get(i).value === value)
				return;
		items.insert(0, {
			value: value,
			isFile: isFile
		});
		save();
	}

	IpcHandler {
		target: "shelf"
		function grab(): void {
			selection.running = true;
		}
		function toggle(): void {
			win.open = !win.open;
		}
	}

	Process {
		id: selection
		command: ["wl-paste", "--primary", "--no-newline", "--type", "text"]
		stdout: StdioCollector {
			onStreamFinished: if (text.trim())
				win.add(text, false)
		}
	}

	Rectangle {
		anchors {
			fill: parent
			margins: 4
		}
		radius: 24
		color: drop.containsDrag ? win.md.primary_container : win.md.surface_container_low
		border.width: drop.containsDrag ? 2 : 1
		border.color: drop.containsDrag ? win.md.primary : win.md.outline_variant
		Behavior on color {
			ColorAnimation {
				duration: 150
			}
		}

		// collapsed
		Column {
			visible: !win.open
			anchors.centerIn: parent
			spacing: 4
			Icon {
				anchors.horizontalCenter: parent.horizontalCenter
				text: drop.containsDrag ? "add_circle" : "inventory_2"
				color: win.md.primary
			}
			Text {
				anchors.horizontalCenter: parent.horizontalCenter
				text: items.count
				color: win.md.on_surface
				font.pixelSize: 12
			}
		}
		MouseArea {
			anchors.fill: parent
			enabled: !win.open
			onClicked: win.open = true
		}

		// expanded
		Item {
			MouseArea {
				anchors.fill: parent
				onClicked: keys.forceActiveFocus()
			}
			visible: win.open
			anchors {
				fill: parent
				margins: 12
			}

			Text {
				x: 4
				height: 36
				verticalAlignment: Text.AlignVCenter
				text: win.showDownloads ? "Downloads" : "Shelf"
				color: win.md.on_surface
				font {
					pixelSize: 18
					weight: Font.Medium
				}
			}
			Row {
				anchors.right: parent.right
				IconButton {
					icon: win.showDownloads ? "inventory_2" : "download"
					onClicked: win.showDownloads = !win.showDownloads
				}
				IconButton {
					visible: !win.showDownloads
					icon: "delete_sweep"
					onClicked: {
						win.clearAll();
					}
				}
				IconButton {
					icon: "chevron_right"
					onClicked: win.open = false
				}
			}

			Column {
				visible: (win.showDownloads ? downloads.count : items.count) === 0
				anchors.centerIn: parent
				spacing: 8
				Icon {
					anchors.horizontalCenter: parent.horizontalCenter
					text: win.showDownloads ? "folder_open" : "place_item"
					font.pixelSize: 48
					color: win.md.primary
				}
				Text {
					text: win.showDownloads ? "No files in Downloads" : "Drop files or text here"
					color: win.md.on_surface_variant
				}
			}

			ListView {
				anchors {
					fill: parent
					topMargin: 48
				}
				model: win.showDownloads ? downloads : items
				spacing: 8
				clip: true

				delegate: Rectangle {
					id: card
					required property int index
					required property var model
					// Downloads entries are read-only: no remove button, never deleted.
					readonly property bool fromDownloads: win.showDownloads
					readonly property string value: fromDownloads ? model.fileUrl.toString() : model.value
					readonly property bool isFile: fromDownloads || model.isFile
					readonly property bool isImage: isFile && /\.(png|jpe?g|webp|gif|svg)$/i.test(value)
					width: ListView.view.width
					height: 64
					radius: 16
					color: area.containsMouse ? win.md.surface_container_highest : win.md.surface_container_high

					Drag.active: area.drag.active
					Drag.dragType: Drag.Automatic
					Drag.supportedActions: Qt.CopyAction
					Drag.mimeData: isFile ? {
						"text/uri-list": value + "\r\n"
					} : {
						"text/plain": value
					// "text/plain;charset=utf-8": value
					}

					Item {
						id: dummy
					}
					MouseArea {
						id: area
						anchors.fill: parent
						hoverEnabled: true
						preventStealing: true
						cursorShape: Qt.OpenHandCursor
						drag.target: dummy
						onPressed: card.grabToImage(r => card.Drag.imageSource = r.url)
						onClicked: if (!card.isFile)
							Quickshell.execDetached(["wl-copy", "--primary", "--", card.value])
					}

					Rectangle {
						id: thumb
						x: 10
						width: 44
						height: 44
						radius: 12
						anchors.verticalCenter: parent.verticalCenter
						color: win.md.secondary_container
						Icon {
							anchors.centerIn: parent
							visible: !card.isImage
							text: card.isFile ? "draft" : "notes"
							color: win.md.on_secondary_container
						}
						Image {
							anchors.fill: parent
							source: card.isImage ? card.value : ""
							sourceSize: Qt.size(88, 88)
							fillMode: Image.PreserveAspectCrop
							asynchronous: true
						}
					}

					Text {
						anchors {
							left: thumb.right
							right: close.left
							leftMargin: 12
							rightMargin: 4
							verticalCenter: parent.verticalCenter
						}
						text: card.isFile ? decodeURIComponent(card.value.split("/").pop()) : card.value
						textFormat: Text.PlainText
						color: win.md.on_surface
						font.pixelSize: 13
						wrapMode: Text.Wrap
						maximumLineCount: 2
						elide: Text.ElideRight
					}

					IconButton {
						id: close
						visible: !card.fromDownloads
						width: visible ? 36 : 0
						anchors {
							right: parent.right
							rightMargin: 6
							verticalCenter: parent.verticalCenter
						}
						icon: "close"
						onClicked: {
							win.removeAt(card.index);
						}
					}
				}
			}
		}
	}

	Rectangle {
		visible: toast.running
		anchors {
			horizontalCenter: parent.horizontalCenter
			bottom: parent.bottom
			bottomMargin: 10
		}
		width: label.implicitWidth + 8
		height: 26
		radius: 13
		color: win.md.inverse_surface
		Text {
			id: label
			anchors.centerIn: parent
			text: "Stored"
			color: win.md.inverse_on_surface
			font.pixelSize: 11
		}
	}

	DropArea {
		id: drop
		anchors.fill: parent
		onDropped: d => {
			if (d.source)
				// dragged from the shelf itself
				return;
			if (d.hasUrls)
				for (const u of d.urls)
					win.add(u.toString(), u.toString().startsWith("file://"));
			else if (d.hasText)
				win.add(d.text, false);
			d.accept(Qt.CopyAction);
		}
		HoverHandler {
			id: shelfHover
			onHoveredChanged: if (hovered)
				keys.forceActiveFocus()
		}
	}
}
