pragma Singleton
import QtQuick
import Quickshell
import "../"

// Edit this file to configure notifications. Changes hot-reload.
Singleton {
	// ── Popups ──
	// Screen to show popups on (see `umbriel outputs`). Empty = first screen.
	property string popupScreen: ""
	property string popupPosition: "bottom-right" // top-left, top, top-right, bottom-left, bottom, bottom-right
	property int popupWidth: 400
	property int popupMargin: 12             // gap from the screen edges
	property int popupSpacing: 10            // gap between stacked popups
	property int maxPopups: 4                // older popups still go to the panel
	property int bodyLinesPopup: 3           // body lines shown in a popup before eliding

	// Seconds a popup stays up, used when the app doesn't ask for its own timeout. 0 = until dismissed.
	property int timeoutLow: 5
	property int timeoutNormal: 8
	property int timeoutCritical: 0
	// Ignore app-provided timeouts and always use the values above.
	property bool forceTimeouts: false
	// Critical notifications still pop up while Do Not Disturb is on.
	property bool criticalBypassesDnd: true

	// ── Panel ──
	property int panelWidth: 440
	property int panelMargin: 12
	property bool closeOnClickOutside: true
	property int bodyLinesPanel: 6

	// ── Behavior ──
	// Clicking a notification runs its default action (if any), then dismisses it.
	property bool clickToActivate: true
	// Clicking also focuses the app's window when the notification has no default action.
	property bool focusAppOnClick: true
	// Focus the window even when there is a default action (for apps whose action doesn't raise them).
	property bool focusAppAlways: false
	// Close the notification panel after jumping to an app.
	property bool closePanelOnFocus: true
	// Notifications that ask to be transient are dropped once their popup hides instead of going to the panel.
	property bool honorTransient: true

	// Command run when a notification pops up (skipped in Do Not Disturb). Empty list = no sound.
	property var soundCommand: ["pw-play", Quickshell.env("HOME") + "/.local/share/sounds/notification/TeamRadioF1FX.mp3"]
	property bool soundOnLowUrgency: false

	// ── Waybar ──
	// Signal Waybar whenever its notification module would look different.
	property bool waybarIntegration: true
	property int waybarSignal: 8             // N in SIGRTMIN+N; must match "signal" in the Waybar module
	property int waybarTooltipItems: 5       // latest notifications listed in the tooltip
	property int waybarTooltipChars: 60      // longer app names and summaries are cut

	// ── Look ──
	property string font: "Poppins"
	property string iconFont: "Material Symbols Rounded"
	property int radius: 24
	property int iconSize: 44
	property int animDuration: 400           // ms, slide in/out
	property real bgOpacity: Colors.transparency
	property color bgColor: Colors.md3.surface_container
	property color panelBgColor: Colors.md3.surface_container_low
	property color cardColor: Colors.md3.surface_container_high
	property color cardHoverColor: Colors.md3.surface_container_highest
	property color borderColor: Colors.md3.outline_variant
	property color textColor: Colors.md3.on_surface
	property color mutedTextColor: Colors.md3.on_surface_variant
	property color accentColor: Colors.md3.primary
	property color iconBgColor: Colors.md3.secondary_container
	property color iconFgColor: Colors.md3.on_secondary_container
	property color actionColor: Colors.md3.secondary_container
	property color actionTextColor: Colors.md3.on_secondary_container
	property color criticalColor: Colors.md3.error
	property color criticalBgColor: Colors.md3.error_container
	property color criticalTextColor: Colors.md3.on_error_container
}
