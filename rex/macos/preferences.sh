#!/usr/bin/env bash
# Optional Mac client preferences for Rex 1.0.1. Quit the app before applying.
set -euo pipefail

if [[ "$(uname -s)" != Darwin ]] || pgrep -x Rex >/dev/null; then
  printf 'Run this on macOS with Rex.app closed.\n' >&2
  exit 1
fi

# Set individual preferences so host, session and account data stay local.
rex_preference() {
  defaults write com.superlogical.rex "$@"
}

rex_preference Workspace.appearance -string dark
rex_preference Workspace.interfaceStyle -string blendTheme
rex_preference Workspace.animationStyle -string off
rex_preference Workspace.usesAdvancedCustomization -bool true
rex_preference Workspace.experiments.isAdvancedAppearanceEnabled -bool true
rex_preference Workspace.windowTransparencyPercent -int 44

rex_preference Workspace.paneDensity -string compact
rex_preference Workspace.focusFollowsMouse -bool false
rex_preference Workspace.showsPaneHeaders -bool false
rex_preference Workspace.paneHeaderVisibility -string onHover
rex_preference Workspace.showsActivePaneBorder -bool true
rex_preference Workspace.activePaneBorderColor -string blue
rex_preference Workspace.activePaneBorderOpacity -float 0.25492876838235295
rex_preference Workspace.activePaneBorderTransition -string off
rex_preference Workspace.inactivePaneContentOpacity -float 1
rex_preference Workspace.inactivePaneSurfaceOpacity -float 1

rex_preference Workspace.tabStyle -string vertical
rex_preference Workspace.tabBarEdge -string top
rex_preference Workspace.tabIconTintMode -string off
rex_preference Workspace.toolbarBehavior -string onHover
rex_preference Workspace.sidebarPosition -string left
rex_preference Workspace.sidebarTextPointSize -float 13
rex_preference Workspace.sidebarWidth -float 167
rex_preference Workspace.sidebarShowsActivity -bool false
rex_preference Workspace.activityGrouping -string priority
rex_preference Workspace.quickTerminalPin -string top
rex_preference Workspace.quickTerminalToolbarBehavior -string hidden
rex_preference rex.agents.names-sessions -bool false
