//@ pragma UseQApplication
import QtQuick
import Quickshell
import "./dock"
import "./notifications"
import "./widgets"

ShellRoot {
	// Activate {
	// 	id: w
	// }
	// StatusBar {
	// 	id: statusBar
	// }
	RoundedOverlay {
		id: roundedOverlay
	}
	// DateAndTime {
	// 	id: dateAndTime
	// }
	VolumeOsd {
		id: volumeOsd
	}
	Widgets {
		id: widgets
	}
	// One instance for all screens; hides with the other widgets (ShellState.isWidgetsActive).
	DropShelf {
		id: dropShelf
		screens: []                 // screen names, e.g. ["eDP-1", "HDMI-A-1"]; empty = all screens
		// sides: ({})                 // per screen, e.g. ({ "eDP-1": "right", "HDMI-A-1": "bottom-left" })
		sides: ({
				"eDP-1": "bottom-left",
				"DP-1": "bottom-right"
			})
		defaultSide: "left"        // left, right, top-left, top-right, bottom-left, bottom-right
		cornerMargin: 0            // gap from the top/bottom edge when in a corner
		sharedItems: true           // false = each screen keeps its own list; drag cards between screens to move them
		hideWithWidgets: true
	}
	WeatherBar {
		id: weatherBar
	}
	Dock {
		id: dock
	}
	ClipBox {
		id: clipBox
	}
	NotificationPopups {
		id: notificationPopups
	}
	NotificationPanel {
		id: notificationPanel
	}
}
