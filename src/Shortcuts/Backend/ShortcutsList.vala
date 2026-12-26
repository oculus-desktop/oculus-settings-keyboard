/*
* Copyright (c) 2017-2018 elementary, LLC. (https://elementary.io)
*
* This program is free software; you can redistribute it and/or
* modify it under the terms of the GNU General Public
* License as published by the Free Software Foundation; either
* version 2 of the License, or (at your option) any later version.
*
* This program is distributed in the hope that it will be useful,
* but WITHOUT ANY WARRANTY; without even the implied warranty of
* MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU
* General Public License for more details.
*
* You should have received a copy of the GNU General Public
* License along with this program; if not, write to the
* Free Software Foundation, Inc., 51 Franklin Street, Fifth Floor,
* Boston, MA 02110-1301 USA
*/

namespace Keyboard.Shortcuts {
    struct Group {
        public string icon_name;
        public string label;
    }

    public class Action : Object {
        public SectionID section_id { get; construct; }
        public Schema schema { get; construct; }
        public string action { get; construct; }
        public string key { get; construct; }

        public Action (SectionID section_id, Schema schema, string action, string key) {
            Object (
                section_id: section_id,
                schema: schema,
                action: action,
                key: key
            );
        }
    }

    class ShortcutsList : GLib.Object {
        public Group windows_group;
        public Group workspaces_group;
        public Group screenshot_group;
        public Group launchers_group;
        public Group media_group;
        public Group a11y_group;
        public Group system_group;
        public Group keyboard_layouts_group;
        public Group custom_group;

        public ListStore list_store { get; private set; }

        private static GLib.Once<ShortcutsList> instance;
        public static unowned ShortcutsList get_default () {
            return instance.once (() => {
                return new ShortcutsList ();
            });
        }

        private ShortcutsList () {}

        construct {
            list_store = new GLib.ListStore (typeof (Keyboard.Shortcuts.Action));

            windows_group = Group ();
            windows_group.icon_name = "com.oculusdesktop.settings.keyboard.windows";
            windows_group.label = _("Windows");
            add_action (SectionID.WINDOWS, Schema.WM, _("Close"), "close");
            add_action (SectionID.WINDOWS, Schema.WM, _("Lower"), "lower");
            add_action (SectionID.WINDOWS, Schema.WM, _("Maximize"), "maximize");
            add_action (SectionID.WINDOWS, Schema.WM, _("Unmaximize"), "unmaximize");
            add_action (SectionID.WINDOWS, Schema.WM, _("Toggle Maximized"), "toggle-maximized");
            add_action (SectionID.WINDOWS, Schema.WM, _("Hide"), "minimize");
            add_action (SectionID.WINDOWS, Schema.GALA, _("Hide or restore all windows"), "minimize-all");
            add_action (SectionID.WINDOWS, Schema.WM, _("Toggle Fullscreen"), "toggle-fullscreen");
            add_action (SectionID.WINDOWS, Schema.WM, _("Toggle on all Workspaces"), "toggle-on-all-workspaces");
            add_action (SectionID.WINDOWS, Schema.WM, _("Toggle always on Top"), "toggle-above");
            add_action (SectionID.WINDOWS, Schema.WM, _("Cycle Windows"), "switch-windows");
            add_action (SectionID.WINDOWS, Schema.WM, _("Cycle Windows backwards"), "switch-windows-backward");
            add_action (SectionID.WINDOWS, Schema.WM, _("Cycle Windows of application"), "switch-group");
            add_action (SectionID.WINDOWS, Schema.WM, _("Cycle Windows of application backwards"), "switch-group-backward");
            add_action (SectionID.WINDOWS, Schema.MUTTER, _("Tile Left"), "toggle-tiled-left");
            add_action (SectionID.WINDOWS, Schema.MUTTER, _("Tile Right"), "toggle-tiled-right");
            add_action (SectionID.WINDOWS, Schema.GALA, _("Window Overview"), "expose-windows");
            add_action (SectionID.WINDOWS, Schema.GALA, _("Show All Windows"), "expose-all-windows");
            add_action (SectionID.WINDOWS, Schema.GALA, _("Picture in Picture Mode"), "pip");
            add_action (SectionID.WINDOWS, Schema.WM, _("Move to display above"), "move-to-monitor-up");
            add_action (SectionID.WINDOWS, Schema.WM, _("Move to display below"), "move-to-monitor-down");
            add_action (SectionID.WINDOWS, Schema.WM, _("Move to right display"), "move-to-monitor-right");
            add_action (SectionID.WINDOWS, Schema.WM, _("Move to left display"), "move-to-monitor-left");
            add_action (SectionID.WINDOWS, Schema.GALA, _("Toggle Auto-Tiling"), "tiling-toggle");
            add_action (SectionID.WINDOWS, Schema.GALA, _("Float or tile window"), "tiling-float");
            add_action (SectionID.WINDOWS, Schema.GALA, _("Flip tile split"), "tiling-flip");
            add_action (SectionID.WINDOWS, Schema.GALA, _("Stack window with neighbor"), "tiling-stack");
            add_action (SectionID.WINDOWS, Schema.GALA, _("Next window in stack"), "tiling-stack-next");
            add_action (SectionID.WINDOWS, Schema.GALA, _("Previous window in stack"), "tiling-stack-previous");
            add_action (SectionID.WINDOWS, Schema.GALA, _("Focus tile left"), "tiling-focus-left");
            add_action (SectionID.WINDOWS, Schema.GALA, _("Focus tile right"), "tiling-focus-right");
            add_action (SectionID.WINDOWS, Schema.GALA, _("Focus tile up"), "tiling-focus-up");
            add_action (SectionID.WINDOWS, Schema.GALA, _("Focus tile down"), "tiling-focus-down");
            add_action (SectionID.WINDOWS, Schema.GALA, _("Move tile left"), "tiling-move-left");
            add_action (SectionID.WINDOWS, Schema.GALA, _("Move tile right"), "tiling-move-right");
            add_action (SectionID.WINDOWS, Schema.GALA, _("Move tile up"), "tiling-move-up");
            add_action (SectionID.WINDOWS, Schema.GALA, _("Move tile down"), "tiling-move-down");
            add_action (SectionID.WINDOWS, Schema.GALA, _("Resize tile left"), "tiling-resize-left");
            add_action (SectionID.WINDOWS, Schema.GALA, _("Resize tile right"), "tiling-resize-right");
            add_action (SectionID.WINDOWS, Schema.GALA, _("Resize tile up"), "tiling-resize-up");
            add_action (SectionID.WINDOWS, Schema.GALA, _("Resize tile down"), "tiling-resize-down");

            workspaces_group = Group ();
            workspaces_group.icon_name = "preferences-desktop-workspaces";
            workspaces_group.label = _("Workspaces");
            add_action (SectionID.WORKSPACES, Schema.GALA, _("Multitasking View"), "toggle-multitasking-view");
            add_action (SectionID.WORKSPACES, Schema.WM, _("Switch left"), "switch-to-workspace-left");
            add_action (SectionID.WORKSPACES, Schema.WM, _("Switch right"), "switch-to-workspace-right");
            add_action (SectionID.WORKSPACES, Schema.GALA, _("Switch to first"), "switch-to-workspace-first");
            var source = SettingsSchemaSource.get_default ();
            var gala = source != null ? source.lookup ("io.elementary.desktop.wm.keybindings", true) : null;
            add_action (SectionID.WORKSPACES, Schema.GALA, _("Switch to new"), new_workspace_key (gala));
            add_action (SectionID.WORKSPACES, Schema.WM, _("Switch to workspace 1"), "switch-to-workspace-1");
            add_action (SectionID.WORKSPACES, Schema.WM, _("Switch to workspace 2"), "switch-to-workspace-2");
            add_action (SectionID.WORKSPACES, Schema.WM, _("Switch to workspace 3"), "switch-to-workspace-3");
            add_action (SectionID.WORKSPACES, Schema.WM, _("Switch to workspace 4"), "switch-to-workspace-4");
            add_action (SectionID.WORKSPACES, Schema.WM, _("Switch to workspace 5"), "switch-to-workspace-5");
            add_action (SectionID.WORKSPACES, Schema.WM, _("Switch to workspace 6"), "switch-to-workspace-6");
            add_action (SectionID.WORKSPACES, Schema.WM, _("Switch to workspace 7"), "switch-to-workspace-7");
            add_action (SectionID.WORKSPACES, Schema.WM, _("Switch to workspace 8"), "switch-to-workspace-8");
            add_action (SectionID.WORKSPACES, Schema.WM, _("Switch to workspace 9"), "switch-to-workspace-9");
            add_action (SectionID.WORKSPACES, Schema.GALA, _("Cycle workspaces"), "cycle-workspaces-next");
            add_action (SectionID.WORKSPACES, Schema.GALA, _("Cycle workspaces backwards"), "cycle-workspaces-previous");
            add_action (SectionID.WORKSPACES, Schema.WM, _("Move to workspace 1"), "move-to-workspace-1");
            add_action (SectionID.WORKSPACES, Schema.WM, _("Move to workspace 2"), "move-to-workspace-2");
            add_action (SectionID.WORKSPACES, Schema.WM, _("Move to workspace 3"), "move-to-workspace-3");
            add_action (SectionID.WORKSPACES, Schema.WM, _("Move to workspace 4"), "move-to-workspace-4");
            add_action (SectionID.WORKSPACES, Schema.WM, _("Move to workspace 5"), "move-to-workspace-5");
            add_action (SectionID.WORKSPACES, Schema.WM, _("Move to workspace 6"), "move-to-workspace-6");
            add_action (SectionID.WORKSPACES, Schema.WM, _("Move to workspace 7"), "move-to-workspace-7");
            add_action (SectionID.WORKSPACES, Schema.WM, _("Move to workspace 8"), "move-to-workspace-8");
            add_action (SectionID.WORKSPACES, Schema.WM, _("Move to workspace 9"), "move-to-workspace-9");
            add_action (SectionID.WORKSPACES, Schema.WM, _("Move to left workspace"), "move-to-workspace-left");
            add_action (SectionID.WORKSPACES, Schema.WM, _("Move to right workspace"), "move-to-workspace-right");

            screenshot_group = Group ();
            screenshot_group.icon_name = "accessories-screenshot-tool";
            screenshot_group.label = _("Screenshots");
            add_action (SectionID.SCREENSHOTS, Schema.GALA, _("Grab the whole screen"), "screenshot");
            add_action (SectionID.SCREENSHOTS, Schema.GALA, _("Copy the whole screen to clipboard"), "screenshot-clip");
            add_action (SectionID.SCREENSHOTS, Schema.GALA, _("Grab the current window"), "window-screenshot");
            add_action (SectionID.SCREENSHOTS, Schema.GALA, _("Copy the current window to clipboard"), "window-screenshot-clip");
            add_action (SectionID.SCREENSHOTS, Schema.GALA, _("Select an area to grab"), "area-screenshot");
            add_action (SectionID.SCREENSHOTS, Schema.GALA, _("Copy an area to clipboard"), "area-screenshot-clip");

            launchers_group = Group ();
            launchers_group.icon_name = "com.oculusdesktop.settings.keyboard.applications";
            launchers_group.label = _("Applications");
            add_action (SectionID.APPS, Schema.MEDIA, _("Email"), "email");
            add_action (SectionID.APPS, Schema.MEDIA, _("Home Folder"), "home");
            add_action (SectionID.APPS, Schema.MEDIA, _("Music"), "media");
            add_action (SectionID.APPS, Schema.GALA, _("Terminal"), "terminal");
            // AI is one per-user switch (Settings, AI): with it off the agent shortcut is not listed at all
            var ai_schemas = SettingsSchemaSource.get_default ();
            if (ai_schemas == null || ai_schemas.lookup ("com.oculusdesktop.ai", true) == null
                || new GLib.Settings ("com.oculusdesktop.ai").get_boolean ("enabled")) {
                add_action (SectionID.APPS, Schema.GALA, _("AI Agent"), "ai-agent");
            }
            add_action (SectionID.APPS, Schema.MEDIA, _("Internet Browser"), "www");
            add_action (SectionID.APPS, Schema.DOCK, _("Launch first dock item"), "launch-dock-1");
            add_action (SectionID.APPS, Schema.DOCK, _("Launch second dock item"), "launch-dock-2");
            add_action (SectionID.APPS, Schema.DOCK, _("Launch third dock item"), "launch-dock-3");
            add_action (SectionID.APPS, Schema.DOCK, _("Launch fourth dock item"), "launch-dock-4");
            add_action (SectionID.APPS, Schema.DOCK, _("Launch fifth dock item"), "launch-dock-5");
            add_action (SectionID.APPS, Schema.DOCK, _("Launch sixth dock item"), "launch-dock-6");
            add_action (SectionID.APPS, Schema.DOCK, _("Launch seventh dock item"), "launch-dock-7");
            add_action (SectionID.APPS, Schema.DOCK, _("Launch eighth dock item"), "launch-dock-8");
            add_action (SectionID.APPS, Schema.DOCK, _("Launch ninth dock item"), "launch-dock-9");

            media_group = Group ();
            media_group.icon_name = "applications-multimedia";
            media_group.label = _("Media");
            add_action (SectionID.MEDIA, Schema.SOUND_INDICATOR, _("Volume Up"), "volume-up");
            add_action (SectionID.MEDIA, Schema.SOUND_INDICATOR, _("Volume Down"), "volume-down");
            add_action (SectionID.MEDIA, Schema.SOUND_INDICATOR, _("Mute"), "volume-mute");
            add_action (SectionID.MEDIA, Schema.MEDIA, _("Play/Pause"), "play");
            add_action (SectionID.MEDIA, Schema.MEDIA, _("Pause"), "pause");
            add_action (SectionID.MEDIA, Schema.MEDIA, _("Stop"), "stop");
            add_action (SectionID.MEDIA, Schema.MEDIA, _("Previous Track"), "previous");
            add_action (SectionID.MEDIA, Schema.MEDIA, _("Next Track"), "next");
            add_action (SectionID.MEDIA, Schema.MEDIA, _("Eject"), "eject");

            a11y_group = Group ();
            a11y_group.icon_name = "preferences-desktop-accessibility";
            a11y_group.label = _("Universal Access");
            add_action (SectionID.A11Y, Schema.MEDIA, _("Decrease Text Size"), "decrease-text-size");
            add_action (SectionID.A11Y, Schema.MEDIA, _("Increase Text Size"), "increase-text-size");
            add_action (SectionID.A11Y, Schema.GALA, _("Magnifier Zoom in"), "zoom-in");
            add_action (SectionID.A11Y, Schema.GALA, _("Magnifier Zoom out"), "zoom-out");
            add_action (SectionID.A11Y, Schema.MEDIA, _("Toggle On Screen Keyboard"), "on-screen-keyboard");
            add_action (SectionID.A11Y, Schema.MEDIA, _("Toggle Screenreader"), "screenreader");

            system_group = Group ();
            system_group.icon_name = "preferences-system";
            system_group.label = _("System");
            add_action (SectionID.SYSTEM, Schema.GALA, _("Applications Menu"), "panel-main-menu");
            add_action (SectionID.SYSTEM, Schema.MEDIA, _("Lock"), "screensaver");
            add_action (SectionID.SYSTEM, Schema.MEDIA, _("Log Out"), "logout");
            add_action (SectionID.SYSTEM, Schema.MUTTER, _("Cycle display mode"), "switch-monitor");

            keyboard_layouts_group = Group ();
            keyboard_layouts_group.icon_name = "preferences-desktop-locale";
            keyboard_layouts_group.label = _("Keyboard Layouts");
            add_action (SectionID.KEYBOARD_LAYOUTS, Schema.GALA, _("Switch Keyboard Layout"), "switch-input-source");
            add_action (SectionID.KEYBOARD_LAYOUTS, Schema.GALA, _("Switch Keyboard Layout Backwards"), "switch-input-source-backward");
            add_action (SectionID.KEYBOARD_LAYOUTS, Schema.IBUS, _("Enable Emoji Typing"), "hotkey");
            add_action (SectionID.KEYBOARD_LAYOUTS, Schema.IBUS, _("Enable Unicode Typing"), "unicode-hotkey");

            custom_group = Group ();
            custom_group.icon_name = "applications-other";
            custom_group.label = _("Custom");
        }

        // Gala renamed this key, as Mutter owns the old name. The Gala that is installed may be from either side of that.
        public static unowned string new_workspace_key (SettingsSchema? gala) {
            return gala != null && gala.has_key ("switch-to-workspace-end")
                ? "switch-to-workspace-end" : "switch-to-workspace-last";
        }

        public void add_action (SectionID section_id, Schema schema, string action, string key) {
            var action_object = new Keyboard.Shortcuts.Action (section_id, schema, action, key);

            if (Settings.get_default ().valid (schema, key)) {
                list_store.append (action_object);
            }
        }
    }
}
