pragma Singleton
import QtQuick
import Quickshell
import qs

// Edit this file to configure the dock. Changes hot-reload.
Singleton {
	// "bottom", "top", "left" or "right"
	property string position: "bottom"

	// Screen names to show the dock on (see `niri msg outputs`). Empty = all screens.
	property var screens: []

	// Desktop entry IDs (the .desktop filename without ".desktop"), in dock order.
	property var pinnedApps: ["zen", "Alacritty", "org.gnome.Nautilus", "dev.zed.Zed", "slack"]

	// Also show apps that are open but not pinned.
	property bool showRunning: true

	property int iconSize: 38
	property int spacing: 12      // gap between icons
	property int padding: 14      // gap between icons and the dock's edge
	property int margin: 16       // gap between the dock and the screen edge
	property int radius: 20
	property real opacity: 0.55  // background opacity, 0–1

	property real hoverScale: 1.15
	property bool bounceOnHover: true

	// Hide until the pointer touches the screen edge.
	property bool autoHide: true
	property int hideDelay: 700  // ms after the pointer leaves

	// With autoHide on, keep the dock shown while the current workspace on that screen has no windows.
	property bool showOnEmptyWorkspace: ShellState.isWidgetsActive

	// Reserve screen space so windows don't go under the dock (ignored when autoHide is on).
	property bool reserveSpace: true

	// Stop the compositor from warping the cursor to a window focused from the dock.
	// Keybind focus changes still warp. The setting is overridden at runtime only
	// (your compositor config file is never touched) and restored after restoreDelay.
	property bool suppressCursorWarp: false
	// Command that turns the warp off. Runs before the window is activated.
	property var warpOffCommand: ["umbriel", "config", "set", "input.cursor.follows_focus", "false"]
	// Command that restores the warp (`unset` drops the override so the config file value applies again).
	property var warpRestoreCommand: ["umbriel", "config", "unset", "input.cursor.follows_focus"]
	// ms to wait after activating before restoring; raise it if the cursor still jumps.
	property int restoreDelay: 300
	// Only suppress when this is true. Default: running under umbriel (niri has no such setting here).
	property bool warpSuppressionAvailable: CompositorWorkspaces.isUmbriel
}
