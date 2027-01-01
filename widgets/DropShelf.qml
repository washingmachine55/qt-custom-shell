pragma ComponentBehavior: Bound
import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs

// Drop shelf: one window per chosen screen, sharing one set of items, saving and IPC.
// Create it once (in shell.qml), not per screen, or the `shelf` IPC target gets registered twice.
// Hides with the rest of the widgets when ShellState.isWidgetsActive is off.
Scope {
	id: root

	// ── Config ──
	// Screen names to show a shelf on (see `umbriel outputs`). Empty = all screens.
	property var screens: []
	// Position per screen, e.g. { "eDP-1": "right", "HDMI-A-1": "bottom-left" }. Unlisted screens use defaultSide.
	// "left" / "right" = vertically centered on that edge; "top-left", "top-right",
	// "bottom-left", "bottom-right" = pinned to that corner.
	property var sides: ({})
	property string defaultSide: "right"
	// Gap from the screen edges along the vertical axis when in a corner.
	property int cornerMargin: 12
	// true: every shelf shows the same items. false: each screen keeps its own list, and
	// dragging a card onto another screen's shelf moves it there.
	property bool sharedItems: true
	// Hide with the other desktop widgets (ShellState.isWidgetsActive).
	property bool hideWithWidgets: true

	// ── Shared state ──
	// Newest first; each item is { value, isFile, screen }. Reassign, don't mutate in place, so views update.
	property var items: []

	// Asks shelf windows to flash "Stored" / toggle open. "" = every shelf.
	signal stored(string screen)
	signal toggleRequested(string screen)

	function sideFor(screen: string): string {
		return sides[screen] ?? defaultSide;
	}

	function add(value: string, isFile: bool, screen: string) {
		stored(screen);
		if (items.some(i => i.value === value && (sharedItems || i.screen === screen)))
			return;
		items = [{
				value: value,
				isFile: isFile,
				screen: screen
			}, ...items];
		save();
	}

	// Cross-screen drag: hand an item to another screen's list (per-screen lists only).
	function move(item, screen: string) {
		if (sharedItems || !items.includes(item) || item.screen === screen)
			return;
		// Already on the target screen: drop the dragged copy instead of listing it twice.
		if (items.some(i => i !== item && i.value === item.value && i.screen === screen))
			items = items.filter(i => i !== item);
		else {
			item.screen = screen;
			items = [item, ...items.filter(i => i !== item)];
		}
		save();
		stored(screen);
	}

	function remove(item) {
		items = items.filter(i => i !== item);
		cleanup(item.value);
		save();
	}

	function clear(screen: string) {
		const gone = items.filter(i => sharedItems || i.screen === screen);
		items = items.filter(i => !gone.includes(i));
		for (const i of gone)
			cleanup(i.value);
		save();
	}

	// Only deletes images the shelf created, never your own files, and only once nothing lists them.
	function cleanup(value: string) {
		if (value.startsWith("file://" + Quickshell.statePath("paste-")) && !items.some(i => i.value === value))
			Quickshell.execDetached(["rm", "-f", "--", value.slice(7)]);
	}

	FileView {
		id: store
		path: Quickshell.statePath("shelf.json")
		printErrors: false
		onLoaded: {
			try {
				root.items = JSON.parse(text() || "[]").map(i => ({
							value: i.value,
							isFile: !!i.isFile,
							screen: i.screen ?? ""
						}));
			} catch (e) {
				console.warn("DropShelf: could not read shelf.json:", e);
			}
		}
	}

	function save() {
		store.setText(JSON.stringify(items.map(i => ({
					value: i.value,
					isFile: i.isFile,
					screen: i.screen
				}))));
	}

	// Ctrl+V on a shelf: files, a PNG image, or text from the clipboard, added to that screen's shelf.
	property string pasteScreen: ""
	function paste(screen: string) {
		if (pasteProc.running)
			return;
		pasteScreen = screen;
		pasteProc.running = true;
	}

	Process {
		id: pasteProc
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
				if (kind === "file") {
					for (const u of body.split(/\r?\n/))
						if (u.startsWith("file://"))
							root.add(u, true, root.pasteScreen);
				} else if (body.trim())
					root.add(body, false, root.pasteScreen);
			}
		}
	}

	// `grab` stores the primary selection (highlighted text) on the first shelf's screen.
	Process {
		id: selection
		command: ["wl-paste", "--primary", "--no-newline", "--type", "text"]
		stdout: StdioCollector {
			onStreamFinished: if (text.trim())
				root.add(text, false, shelves.instances[0]?.screen?.name ?? "")
		}
	}

	IpcHandler {
		target: "shelf"
		function grab(): void {
			selection.running = true;
		}
		// Toggles every shelf.
		function toggle(): void {
			root.toggleRequested("");
		}
		// Toggles the shelf on one screen, e.g. `toggleOn eDP-1`.
		function toggleOn(screen: string): void {
			root.toggleRequested(screen);
		}
	}

	Variants {
		id: shelves
		model: Quickshell.screens.filter(s => root.screens.length === 0 || root.screens.includes(s.name))

		PanelWindow {
			id: win
			required property var modelData
			screen: modelData

			readonly property string screenName: modelData.name
			readonly property string side: root.sideFor(screenName)
			readonly property bool onLeft: side.endsWith("left")
			readonly property bool onTop: side.startsWith("top")
			readonly property bool onBottom: side.startsWith("bottom")
			property bool open: false
			// Expanded view shows ~/Downloads (read-only) instead of the shelf items.
			property bool showDownloads: false
			readonly property string downloadsDir: Quickshell.env("XDG_DOWNLOAD_DIR") || Quickshell.env("HOME") + "/Downloads"
			readonly property var md: Colors.md3

			visible: !root.hideWithWidgets || ShellState.isWidgetsActive
			// Only left/right anchored = centered on that edge; adding top/bottom pins it to a corner.
			anchors.left: onLeft
			anchors.right: !onLeft
			anchors.top: onTop
			anchors.bottom: onBottom
			margins.top: onTop ? root.cornerMargin : 0
			margins.bottom: onBottom ? root.cornerMargin : 0
			exclusiveZone: 0
			WlrLayershell.layer: WlrLayer.Overlay
			WlrLayershell.namespace: "quickshell-shelf"
			implicitWidth: open ? 340 : 56
			implicitHeight: open ? 460 : 96
			color: "transparent"

			WlrLayershell.keyboardFocus: shelfHover.hovered ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

			Connections {
				target: root
				function onStored(screen) {
					if (root.sharedItems || screen === win.screenName)
						toast.restart();
				}
				function onToggleRequested(screen) {
					if (screen === "" || screen === win.screenName)
						win.open = !win.open;
				}
			}

			Timer {
				id: toast
				interval: 1200
			}

			Item {
				id: keys
				focus: true
				Keys.onPressed: e => {
					if (e.matches(StandardKey.Paste)) {
						root.paste(win.screenName);
						e.accepted = true;
					} else if (e.key === Qt.Key_Escape)
						win.open = false;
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

			ScriptModel {
				id: shelfItems
				values: root.sharedItems ? root.items : root.items.filter(i => i.screen === win.screenName)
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
						text: shelfItems.values.length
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
							onClicked: root.clear(win.screenName)
						}
						IconButton {
							// Points toward the edge the shelf collapses into.
							icon: win.onLeft ? "chevron_left" : "chevron_right"
							onClicked: win.open = false
						}
					}

					Column {
						visible: (win.showDownloads ? downloads.count : shelfItems.values.length) === 0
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
						model: win.showDownloads ? downloads : shelfItems
						spacing: 8
						clip: true

						delegate: Rectangle {
							id: card
							required property var model
							// Downloads entries are read-only: no remove button, never deleted.
							readonly property bool fromDownloads: win.showDownloads
							// The shelf item behind this card (null for downloads); read by other shelves on drop.
							readonly property var shelfItem: fromDownloads ? null : model.modelData
							readonly property string shelfScreen: win.screenName
							readonly property bool isShelfCard: true
							readonly property string value: fromDownloads ? model.fileUrl.toString() : shelfItem?.value ?? ""
							readonly property bool isFile: fromDownloads || !!shelfItem?.isFile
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
								onClicked: root.remove(card.shelfItem)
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
					const src = d.source;
					if (src?.isShelfCard) {
						// Dragged from a shelf: ignore drops back onto the same shelf.
						if (src.shelfScreen === win.screenName)
							return;
						if (src.shelfItem)
							root.move(src.shelfItem, win.screenName);
						else
							// A Downloads card from another screen's shelf.
							root.add(src.value, true, win.screenName);
						d.accept(Qt.CopyAction);
						return;
					}
					if (d.hasUrls)
						for (const u of d.urls)
							root.add(u.toString(), u.toString().startsWith("file://"), win.screenName);
					else if (d.hasText)
						root.add(d.text, false, win.screenName);
					d.accept(Qt.CopyAction);
				}
				HoverHandler {
					id: shelfHover
					onHoveredChanged: if (hovered)
						keys.forceActiveFocus()
				}
			}
		}
	}
}
