pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "."

// Floating popup stack. Only mapped while there are popups (plus time for the last one to slide out).
PanelWindow {
	id: win

	readonly property var cfg: NotificationSettings
	readonly property bool atTop: cfg.popupPosition.startsWith("top")
	readonly property bool atLeft: cfg.popupPosition.endsWith("left")
	readonly property bool atRight: cfg.popupPosition.endsWith("right")
	readonly property bool hasPopups: NotificationService.popups.length > 0

	screen: Quickshell.screens.find(s => s.name === cfg.popupScreen) ?? Quickshell.screens[0]
	visible: hasPopups || linger.running
	onHasPopupsChanged: if (!hasPopups)
		linger.restart()

	Timer {
		id: linger
		interval: win.cfg.animDuration + 100
	}

	color: "transparent"
	focusable: false
	exclusionMode: ExclusionMode.Ignore
	WlrLayershell.layer: WlrLayer.Overlay
	WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
	WlrLayershell.namespace: "quickshell-notifications"

	anchors {
		top: atTop
		bottom: !atTop
		left: atLeft
		right: atRight
	}
	margins {
		top: cfg.popupMargin
		bottom: cfg.popupMargin
		left: cfg.popupMargin
		right: cfg.popupMargin
	}

	// Fixed height so the window doesn't resize mid-animation; input only hits the cards.
	implicitWidth: cfg.popupWidth
	implicitHeight: screen ? screen.height / 1.5 : 800
	mask: Region {
		item: list.contentItem
	}

	ListView {
		id: list
		anchors.fill: parent
		interactive: false
		spacing: win.cfg.popupSpacing
		// Bottom positions grow upward from the edge.
		verticalLayoutDirection: win.atTop ? ListView.TopToBottom : ListView.BottomToTop
		model: ScriptModel {
			values: NotificationService.popups
		}

		delegate: NotificationCard {
			required property var modelData
			width: ListView.view.width
			entry: modelData
			isPopup: true
		}

		// Slide in from the nearest side edge; fade + slide out.
		readonly property real slideFrom: win.atLeft ? -win.width : win.width
		add: Transition {
			ParallelAnimation {
				NumberAnimation {
					property: "x"
					from: list.slideFrom
					to: 0
					duration: win.cfg.animDuration
					easing.type: Easing.OutCubic
				}
				NumberAnimation {
					property: "opacity"
					from: 0
					to: 1
					duration: win.cfg.animDuration
				}
			}
		}
		remove: Transition {
			ParallelAnimation {
				NumberAnimation {
					property: "x"
					to: list.slideFrom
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
				properties: "x,y"
				duration: win.cfg.animDuration
				easing.type: Easing.OutCubic
			}
		}
	}
}
