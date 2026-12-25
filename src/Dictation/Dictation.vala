/*
 * SPDX-License-Identifier: GPL-2.0-or-later
 * SPDX-FileCopyrightText: 2026 Oculus Desktop
 */

/**
 * Dictation (Myna): speak, and the text is typed into the focused app. Speech is recognised on this computer.
 *
 * Turning it on downloads the speech models (oculus-myna-models) and then enables the Myna user services; turning it
 * off disables them. The page only exists when the Myna client is installed.
 */
public class Keyboard.Dictation.Page : Gtk.Box {
    public const string SCHEMA = "com.canonical.Myna.Dictation";
    private const string[] UNITS = { "myna.service", "myna-server.service" };

    private Gtk.Switch on_switch;
    private Gtk.Label status_label;
    private Gtk.ProgressBar progress;
    private Gtk.Button retry_button;
    private bool allow_metered = false;
    private int metered_megabytes = 0;
    private bool busy = false;
    private bool updating = false;

    /**
     * Myna's settings live in one keyfile that its daemon reads, whatever the desktop's own GSettings backend is
     * (the same path as myna-core's store_path). Writing to dconf instead would change nothing for the daemon.
     */
    private static GLib.Settings open_settings () {
        string config;
        if (Environment.get_variable ("GSETTINGS_BACKEND") == "keyfile") {
            config = Environment.get_variable ("XDG_CONFIG_HOME") ?? Path.build_filename (Environment.get_home_dir (), ".config");
        } else {
            var common = Environment.get_variable ("SNAP_USER_COMMON") ?? Path.build_filename (Environment.get_home_dir (), "snap", "myna", "common");
            config = Path.build_filename (common, ".config");
        }
        var backend = SettingsBackend.keyfile_settings_backend_new (Path.build_filename (config, "glib-2.0", "settings", "keyfile"), "/", null);
        var schema = GLib.SettingsSchemaSource.get_default ().lookup (SCHEMA, true);
        return new GLib.Settings.full (schema, backend, null);
    }

    public static bool available () {
        var source = GLib.SettingsSchemaSource.get_default ();
        return source != null && source.lookup (SCHEMA, true) != null
            && Environment.find_program_in_path ("oculus-myna-models") != null;
    }

    construct {
        on_switch = new Gtk.Switch () {
            halign = END,
            valign = CENTER,
            hexpand = true
        };

        var on_header = new Granite.HeaderLabel (_("Dictation")) {
            mnemonic_widget = on_switch,
            secondary_text = _("Speak instead of typing. What you say is turned into text on this computer and never leaves it.")
        };

        var on_grid = new Gtk.Grid () {
            column_spacing = 12
        };
        on_grid.attach (on_header, 0, 0);
        on_grid.attach (on_switch, 1, 0);

        status_label = new Gtk.Label ("") {
            halign = START,
            wrap = true,
            xalign = 0,
            visible = false
        };
        status_label.add_css_class (Granite.CssClass.DIM);

        progress = new Gtk.ProgressBar () {
            visible = false
        };

        retry_button = new Gtk.Button.with_label (_("Try Again")) {
            halign = START,
            visible = false
        };

        var language_names = new string[] {
            _("Automatic"), _("English"), _("Spanish"), _("French"), _("German"), _("Italian"), _("Portuguese"),
            _("Dutch"), _("Polish"), _("Russian"), _("Japanese"), _("Chinese"), _("Korean"), _("Arabic"), _("Hindi")
        };
        language_codes = { "", "en", "es", "fr", "de", "it", "pt", "nl", "pl", "ru", "ja", "zh", "ko", "ar", "hi" };

        var language_dropdown = new Gtk.DropDown.from_strings (language_names) {
            halign = END,
            valign = CENTER,
            hexpand = true
        };
        var language_header = new Granite.HeaderLabel (_("Language")) {
            mnemonic_widget = language_dropdown,
            secondary_text = _("The language you speak. Automatic works out which one it hears.")
        };
        var language_grid = new Gtk.Grid () {
            column_spacing = 12
        };
        language_grid.attach (language_header, 0, 0);
        language_grid.attach (language_dropdown, 1, 0);

        var typing_dropdown = new Gtk.DropDown.from_strings ({ _("When you stop speaking"), _("As you speak") }) {
            halign = END,
            valign = CENTER,
            hexpand = true
        };
        var typing_header = new Granite.HeaderLabel (_("Typing")) {
            mnemonic_widget = typing_dropdown,
            secondary_text = _("As you speak types words while you talk, and uses the graphics card or the processor more, because the Intel NPU only works when you stop.")
        };
        var typing_grid = new Gtk.Grid () {
            column_spacing = 12
        };
        typing_grid.attach (typing_header, 0, 0);
        typing_grid.attach (typing_dropdown, 1, 0);

        var sounds_switch = new Gtk.Switch () {
            halign = END,
            valign = CENTER,
            hexpand = true
        };
        var sounds_header = new Granite.HeaderLabel (_("Sounds")) {
            mnemonic_widget = sounds_switch,
            secondary_text = _("Play a short sound when dictation starts, stops or fails")
        };
        var sounds_grid = new Gtk.Grid () {
            column_spacing = 12
        };
        sounds_grid.attach (sounds_header, 0, 0);
        sounds_grid.attach (sounds_switch, 1, 0);

        var shortcut_header = new Granite.HeaderLabel (_("Shortcut")) {
            secondary_text = _("Press %s to start dictating, and again to stop. You can change it in %s.").printf (
                "<b>Super</b> + <b>V</b>",
                "<a href='settings://input/keyboard/shortcuts/custom'>%s</a>".printf (_("Custom Shortcuts"))
            )
        };

        var settings_box = new Gtk.Box (VERTICAL, 18) {
            sensitive = false
        };
        settings_box.append (language_grid);
        settings_box.append (typing_grid);
        settings_box.append (sounds_grid);
        settings_box.append (shortcut_header);

        orientation = VERTICAL;
        var box = new Gtk.Box (VERTICAL, 12);
        box.append (on_grid);
        box.append (status_label);
        box.append (progress);
        box.append (retry_button);

        var content = new Gtk.Box (VERTICAL, 18) {
            margin_top = 12,
            margin_end = 12,
            margin_bottom = 12,
            margin_start = 12
        };
        content.append (box);
        content.append (settings_box);

        var clamp = new Adw.Clamp () {
            child = content,
            maximum_size = 600,
            tightening_threshold = 600
        };
        append (new Gtk.ScrolledWindow () {
            child = clamp,
            hscrollbar_policy = NEVER,
            hexpand = true,
            vexpand = true
        });

        var settings = open_settings ();
        settings.bind ("sounds", sounds_switch, "active", DEFAULT);

        var typing_choice = settings.get_user_value ("streaming-mode");
        typing_dropdown.selected = typing_choice != null && typing_choice.get_string () == "streaming" ? 1 : 0;
        typing_dropdown.notify["selected"].connect (() => {
            settings.set_string ("streaming-mode", typing_dropdown.selected == 1 ? "streaming" : "batch");
        });

        var current = settings.get_string ("language");
        for (int i = 0; i < language_codes.length; i++) {
            if (language_codes[i] == current) {
                language_dropdown.selected = i;
            }
        }
        language_dropdown.notify["selected"].connect (() => {
            settings.set_string ("language", language_codes[language_dropdown.selected]);
        });

        on_switch.bind_property ("active", settings_box, "sensitive", SYNC_CREATE);

        on_switch.notify["active"].connect (() => {
            if (!updating) {
                if (on_switch.active) {
                    turn_on.begin ();
                } else {
                    turn_off.begin ();
                }
            }
        });
        retry_button.clicked.connect (() => {
            // "Download Anyway" after the metered-connection notice; "Try Again" otherwise
            allow_metered = metered_megabytes > 0;
            on_switch.active = false;
            on_switch.active = true;
        });

        refresh.begin ();
    }

    private string[] language_codes;

    private void set_active (bool value) {
        updating = true;
        on_switch.active = value;
        updating = false;
    }

    private void show_status (string? text, bool error = false) {
        status_label.visible = text != null;
        status_label.label = text ?? "";
        if (error) {
            status_label.remove_css_class (Granite.CssClass.DIM);
            status_label.add_css_class (Granite.CssClass.ERROR);
        } else {
            status_label.remove_css_class (Granite.CssClass.ERROR);
            status_label.add_css_class (Granite.CssClass.DIM);
        }
    }

    private async string run (string[] argv) throws Error {
        var process = new Subprocess.newv (argv, STDOUT_PIPE | STDERR_SILENCE);
        string? output;
        yield process.communicate_utf8_async (null, null, out output, null);
        return output ?? "";
    }

    private async void refresh () {
        try {
            var out_text = yield run ({ "systemctl", "--user", "is-enabled", UNITS[0] });
            set_active (out_text.strip () == "enabled");
        } catch (Error e) {
            warning ("Could not read the dictation service state: %s", e.message);
        }
    }

    private async void turn_on () {
        if (busy) {
            return;
        }
        busy = true;
        retry_button.visible = false;
        retry_button.label = _("Try Again");
        metered_megabytes = 0;
        show_status (_("Checking the speech models…"));
        var started = false;
        try {
            var status = Json.from_string (yield run ({ "oculus-myna-models", "status" })).get_object ();
            if (!status.get_boolean_member ("complete")) {
                yield download_models ();
            }
            // It may have been turned off again during the download
            if (on_switch.active) {
                show_status (_("Starting dictation…"));
                var args = new string[] { "systemctl", "--user", "enable", "--now", UNITS[0], UNITS[1] };
                var process = new Subprocess.newv (args, STDOUT_SILENCE | STDERR_SILENCE);
                yield process.wait_async ();
                if (!process.get_successful ()) {
                    throw new IOError.FAILED (_("The dictation services did not start."));
                }
                started = true;
            }
            progress.visible = false;
            show_status (null);
        } catch (Error e) {
            progress.visible = false;
            set_active (false);
            if (metered_megabytes > 0) {
                show_status (_("You're on a metered connection. The speech models are about %d MB.").printf (metered_megabytes));
                retry_button.label = _("Download Anyway");
            } else {
                show_status (_("Dictation could not be turned on: %s").printf (e.message), true);
            }
            retry_button.visible = true;
        }
        busy = false;

        // The switch was ignored while this ran
        if (started && !on_switch.active) {
            yield turn_off ();
        }
    }

    private async void download_models () throws Error {
        show_status (_("Downloading the speech models. This happens once."));
        progress.fraction = 0;
        progress.visible = true;

        var args = new string[] { "oculus-myna-models", "install" };
        if (allow_metered) {
            args += "--metered-ok";
        }
        metered_megabytes = 0;
        var process = new Subprocess.newv (args, STDOUT_PIPE | STDERR_SILENCE);
        var reader = new DataInputStream (process.get_stdout_pipe ());
        string? failure = null;
        string? line;
        while ((line = yield reader.read_line_async ()) != null) {
            try {
                var object = Json.from_string (line).get_object ();
                if (object.has_member ("fraction")) {
                    progress.fraction = object.get_double_member ("fraction");
                }
                if (object.has_member ("metered")) {
                    metered_megabytes = (int) object.get_int_member ("megabytes");
                }
                if (object.has_member ("error")) {
                    failure = object.get_string_member ("error");
                }
            } catch (Error e) {
                debug ("Unreadable line from oculus-myna-models: %s", line);
            }
        }
        yield process.wait_async ();
        allow_metered = false;
        if (metered_megabytes > 0) {
            throw new IOError.FAILED ("metered");
        }
        if (!process.get_successful ()) {
            throw new IOError.FAILED (failure ?? _("The download did not finish. Check your internet connection."));
        }
    }

    private async void turn_off () {
        if (busy) {
            return;
        }
        busy = true;
        show_status (null);
        retry_button.visible = false;
        try {
            var args = new string[] { "systemctl", "--user", "disable", "--now", UNITS[0], UNITS[1] };
            var process = new Subprocess.newv (args, STDOUT_SILENCE | STDERR_SILENCE);
            yield process.wait_async ();
        } catch (Error e) {
            warning ("Could not stop dictation: %s", e.message);
        }
        busy = false;

        if (on_switch.active) {
            yield turn_on ();
        }
    }
}
