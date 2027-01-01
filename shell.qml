//@ pragma UseQApplication
import QtQuick
import Quickshell
import "./dock"
import "./notifications"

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
