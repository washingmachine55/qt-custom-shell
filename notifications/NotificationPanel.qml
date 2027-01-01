pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../"
import "."

// Notification center: slides in from the right on the focused screen.
// Toggle with `qs -p ~/.config/quickshell/qt-custom-shell ipc call notifications toggle`.
PanelWindow {
	id: win

	readonly property var cfg: NotificationSettings
	readonly property bool open: NotificationService.panelOpen

	// Mapped only while open or sliding out.
	visible: open || slide.running
	color: "transparent"
	exclusionMode: ExclusionMode.Ignore
	WlrLayershell.layer: WlrLayer.Overlay
	WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
	WlrLayershell.namespace: "quickshell-notification-panel"

	// Full screen so clicks outside the panel can close it.
	anchors {
		top: true
		bottom: true
		left: true
		right: true
	}
	mask: Region {
		item: win.cfg.closeOnClickOutside ? backdrop : panel
	}

	MouseArea {
		id: backdrop
		anchors.fill: parent
		enabled: win.cfg.closeOnClickOutside
		onClicked: NotificationService.panelOpen = false
	}

	Rectangle {
		id: panel
		width: win.cfg.panelWidth
		anchors {
			top: parent.top
			bottom: parent.bottom
			right: parent.right
			margins: win.cfg.panelMargin
		}
		radius: win.cfg.radius + 4
		color: Qt.alpha(win.cfg.panelBgColor, win.cfg.bgOpacity)
		border.width: 1
		border.color: win.cfg.borderColor

		// Slide off the right edge when closed.
		property real offset: win.open ? 0 : width + win.cfg.panelMargin * 2
		transform: Translate {
			x: panel.offset
		}
		Behavior on offset {
			NumberAnimation {
				id: slide
				duration: win.cfg.animDuration
				easing.type: win.open ? Easing.OutCubic : Easing.InCubic
			}
		}

		// Swallow clicks so they don't reach the backdrop.
		MouseArea {
			anchors.fill: parent
		}

		focus: win.open
		Keys.onEscapePressed: NotificationService.panelOpen = false

		ColumnLayout {
			anchors.fill: parent
			anchors.margins: 16
			spacing: 12

			// Header: title + count, Do Not Disturb, clear all.
			RowLayout {
				Layout.fillWidth: true
				spacing: 8

				Text {
					text: "Notifications"
					color: win.cfg.textColor
					font.family: win.cfg.font
					font.pixelSize: 20
					font.weight: Font.DemiBold
				}
				Rectangle {
					visible: NotificationService.count > 0
					Layout.preferredWidth: Math.max(22, countText.implicitWidth + 12)
					Layout.preferredHeight: 22
					radius: 11
					color: win.cfg.accentColor
					Text {
						id: countText
						anchors.centerIn: parent
						text: NotificationService.count
						color: Colors.md3.on_primary
						font.family: win.cfg.font
						font.pixelSize: 11
						font.weight: Font.DemiBold
					}
				}
				Item {
					Layout.fillWidth: true
				}

				PanelButton {
					icon: NotificationService.dnd ? "notifications_off" : "notifications_active"
					label: "DnD"
					active: NotificationService.dnd
					onClicked: NotificationService.dnd = !NotificationService.dnd
				}
				PanelButton {
					icon: "clear_all"
					label: "Clear"
					enabled: NotificationService.count > 0
					onClicked: NotificationService.clearAll()
				}
			}

			ListView {
				id: list
				Layout.fillWidth: true
				Layout.fillHeight: true
				clip: true
				spacing: 8
				boundsBehavior: Flickable.StopAtBounds
				model: ScriptModel {
					values: NotificationService.entries
				}
				delegate: NotificationCard {
					required property var modelData
					width: ListView.view.width
					entry: modelData
				}

				add: Transition {
					NumberAnimation {
						property: "opacity"
						from: 0
						to: 1
						duration: win.cfg.animDuration
					}
				}
				remove: Transition {
					ParallelAnimation {
						NumberAnimation {
							property: "x"
							to: list.width
							duration: win.cfg.animDuration
							easing.type: Easing.InCubic
						}
						NumberAnimation {
							property: "opacity"
							to: 0
							duration: win.cfg.animDuration
						}
					}
				}
				displaced: Transition {
					NumberAnimation {
						property: "y"
						duration: win.cfg.animDuration
						easing.type: Easing.OutCubic
					}
				}

				// Empty state.
				Column {
					anchors.centerIn: parent
					visible: list.count === 0
					spacing: 8
					Text {
						anchors.horizontalCenter: parent.horizontalCenter
						text: NotificationService.dnd ? "notifications_paused" : "notifications_none"
						font.family: win.cfg.iconFont
						font.pixelSize: 56
						color: win.cfg.accentColor
						opacity: 0.8
					}
					Text {
						anchors.horizontalCenter: parent.horizontalCenter
						text: NotificationService.dnd ? "Do Not Disturb is on" : "You're all caught up"
						color: win.cfg.mutedTextColor
						font.family: win.cfg.font
						font.pixelSize: 13
					}
				}
			}
		}
	}

	// Tonal pill button; filled when `active`.
	component PanelButton: Rectangle {
		id: btn
		property string icon
		property string label
		property bool active: false
		signal clicked

		implicitWidth: row.implicitWidth + 24
		implicitHeight: 34
		radius: 17
		opacity: enabled ? 1 : 0.4
		color: active ? win.cfg.accentColor : btnHover.hovered ? Qt.lighter(win.cfg.actionColor, 1.15) : win.cfg.actionColor
		Behavior on color {
			ColorAnimation {
				duration: 150
			}
		}

		Row {
			id: row
			anchors.centerIn: parent
			spacing: 6
			Text {
				anchors.verticalCenter: parent.verticalCenter
				text: btn.icon
				font.family: win.cfg.iconFont
				font.pixelSize: 18
				color: btn.active ? Colors.md3.on_primary : win.cfg.actionTextColor
			}
			Text {
				anchors.verticalCenter: parent.verticalCenter
				text: btn.label
				font.family: win.cfg.font
				font.pixelSize: 12
				font.weight: Font.Medium
				color: btn.active ? Colors.md3.on_primary : win.cfg.actionTextColor
			}
		}
		HoverHandler {
			id: btnHover
		}
		TapHandler {
			enabled: btn.enabled
			onTapped: btn.clicked()
		}
	}
}
