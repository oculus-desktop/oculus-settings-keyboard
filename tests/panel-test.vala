// The panel against stand-in schemas: input sources, XKB options, shortcuts, and its pages driven

private delegate bool Condition ();

private static void wait_for (Condition condition, string what) {
    var deadline = get_monotonic_time () + 10 * TimeSpan.SECOND;
    while (!condition ()) {
        if (get_monotonic_time () > deadline) {
            error ("Timed out waiting for %s", what);
        }

        MainContext.default ().iteration (false);
    }
}

// A temporary home, and GTK. False when there is no display
private static bool set_up (ref unowned string[] args, out string home) {
    try {
        home = DirUtils.make_tmp ("keyboard-test-XXXXXX");
    } catch (Error e) {
        error ("%s", e.message);
    }

    // Before anything asks GLib for a user folder
    Environment.set_variable ("HOME", home, true);
    Environment.set_variable ("XDG_DATA_HOME", home + "/data", true);
    Environment.set_variable ("XDG_CONFIG_HOME", home + "/config", true);

    // An application to make a shortcut for, there before GLib first lists applications
    var apps = home + "/data/applications";
    DirUtils.create_with_parents (apps, 0755);
    try {
        FileUtils.set_contents (apps + "/org.example.Editor.desktop",
                                "[Desktop Entry]\nType=Application\nName=Editor\nExec=true\n");
    } catch (Error e) {
        error ("%s", e.message);
    }

    if (!Gtk.init_check ()) {
        return false;
    }

    Test.init (ref args);
    // Theme and service warnings of a bare test session are not failures; criticals still are
    Log.set_always_fatal (LogLevelFlags.LEVEL_ERROR | LogLevelFlags.LEVEL_CRITICAL);
    return true;
}

private static string sources_setting () {
    return new GLib.Settings ("org.gnome.desktop.input-sources").get_value ("sources").print (false);
}

private static void input_sources_round_trip () {
    var xkb = Keyboard.InputSource.new_xkb ("us", "dvorak");
    assert_cmpstr (xkb.name, EQ, "us+dvorak");
    assert_cmpstr (xkb.to_variant ().print (false), EQ, "('xkb', 'us+dvorak')");
    assert_cmpstr (Keyboard.InputSource.new_xkb ("fr", "").name, EQ, "fr");

    var ibus = Keyboard.InputSource.new_from_variant (new Variant ("(ss)", "ibus", "anthy"));
    assert_true (ibus.layout_type == Keyboard.LayoutType.IBUS);
    assert_true (ibus.equal (Keyboard.InputSource.new_ibus ("anthy")));
    assert_false (ibus.equal (Keyboard.InputSource.new_xkb ("anthy", null)));
    assert_null (Keyboard.InputSource.new_from_variant (new Variant ("(ss)", "other", "x")));
}

private static void layouts_are_kept_in_the_settings () {
    var settings = Keyboard.SourceSettings.get_instance ();
    assert_cmpstr (sources_setting (), EQ, "[('xkb', 'us')]");

    assert_true (settings.add_layout (Keyboard.InputSource.new_xkb ("fr", null)));
    assert_false (settings.add_layout (Keyboard.InputSource.new_xkb ("fr", null)));
    assert_false (settings.add_layout (null));
    assert_cmpstr (sources_setting (), EQ, "[('xkb', 'us'), ('xkb', 'fr')]");

    // Input methods sort after the layouts, and are preloaded by IBus
    assert_true (settings.add_active_engine ("anthy"));
    assert_false (settings.add_active_engine ("anthy"));
    assert_cmpstr (sources_setting (), EQ, "[('xkb', 'us'), ('xkb', 'fr'), ('ibus', 'anthy')]");
    assert_cmpstr (string.joinv (",", new GLib.Settings ("org.freedesktop.ibus.general").get_strv ("engines-order")), EQ, "anthy");

    // Moving down follows the active layout; a layout never changes places with an input method
    settings.active_index = 0;
    settings.switch_items (0, false);
    assert_cmpstr (sources_setting (), EQ, "[('xkb', 'fr'), ('xkb', 'us'), ('ibus', 'anthy')]");
    assert_cmpuint (settings.active_index, EQ, 1);
    settings.switch_items (1, false);
    assert_cmpstr (sources_setting (), EQ, "[('xkb', 'fr'), ('xkb', 'us'), ('ibus', 'anthy')]");

    settings.set_active_engine_name ("anthy");
    assert_cmpstr (settings.active_input_source.name, EQ, "anthy");

    settings.active_engines = {};
    settings.remove_layout (0);
    assert_cmpstr (sources_setting (), EQ, "[('xkb', 'us')]");
}

private static void changes_from_outside_are_read () {
    var settings = Keyboard.SourceSettings.get_instance ();
    var heard = 0;
    var handler = settings.external_layout_change.connect (() => heard++);
    var gsettings = new GLib.Settings ("org.gnome.desktop.input-sources");
    gsettings.set_value ("sources", new Variant.parsed ("[('xkb', 'jp'), ('xkb', 'us')]"));
    assert_cmpint (heard, GT, 0);

    string[] names = {};
    settings.foreach_layout ((source) => names += source.name);
    assert_cmpstr (string.joinv (",", names), EQ, "jp,us");

    // An index that has gone falls back to the first
    settings.active_index = 7;
    assert_cmpstr (settings.active_input_source.name, EQ, "jp");
    settings.disconnect (handler);
}

private static void xkb_options_keep_each_other () {
    var gsettings = new GLib.Settings ("org.gnome.desktop.input-sources");
    gsettings.set_strv ("xkb-options", { "compose:ralt", "caps:none" });

    var modifier = new Keyboard.XkbModifier ("caps");
    modifier.append_xkb_option ("", "Default");
    modifier.append_xkb_option ("caps:none", "Disabled");
    modifier.append_xkb_option ("ctrl:nocaps", "Ctrl");
    modifier.set_default_command ("");
    modifier.set_default_command ("not-an-option");
    var settings = Keyboard.SourceSettings.get_instance ();
    settings.add_xkb_modifier (modifier);
    assert_true (settings.get_xkb_modifier_by_name ("caps") == modifier);
    assert_null (settings.get_xkb_modifier_by_name ("nothing"));
    assert_cmpstr (modifier.get_active_command (), EQ, "caps:none");

    modifier.update_active_command ("ctrl:nocaps");
    assert_cmpstr (string.joinv (" ", gsettings.get_strv ("xkb-options")), EQ, "compose:ralt ctrl:nocaps");
    modifier.update_active_command ("bogus");
    assert_cmpstr (modifier.get_active_command (), EQ, "ctrl:nocaps");
    modifier.update_active_command ("");
    assert_cmpstr (gsettings.get_strv ("xkb-options")[0], EQ, "compose:ralt");

    // Another program changing the option is picked up
    gsettings.set_strv ("xkb-options", { "caps:none" });
    assert_cmpstr (modifier.get_active_command (), EQ, "caps:none");
}

private static void layout_names_come_from_the_rules () {
    var handler = Keyboard.XkbLayoutHandler.get_instance ();
    assert_cmpuint (handler.languages.size (), EQ, 3);
    assert_cmpstr (handler.get_display_name ("fr"), EQ, "French");
    assert_cmpstr (handler.get_display_name ("us+dvorak"), EQ, "English (Dvorak)");

    var variants = handler.get_variants_for_language ("us");
    assert_cmpuint (variants.size (), EQ, 3);
    assert_cmpstr (variants.get (""), EQ, "Default");
    assert_cmpuint (handler.get_variants_for_language ("fr").size (), EQ, 1);
}

private static void shortcuts_parse_and_read_back () {
    var close = new Keyboard.Shortcuts.Shortcut.parse ("<Super>q");
    assert_cmpstr (close.to_readable (), EQ, "⌘ + Q");
    assert_cmpstr (close.to_gsettings (), EQ, "<Super>q");
    // Capitals are the same key
    assert_true (new Keyboard.Shortcuts.Shortcut (Gdk.Key.Q, Gdk.ModifierType.SUPER_MASK).is_equal (close));
    assert_cmpstr (new Keyboard.Shortcuts.Shortcut.parse ("<Shift><Control><Alt>Up").to_readable (), EQ, "Shift + Ctrl + Alt + ↑");

    // Keys that are needed for typing cannot be taken
    foreach (unowned var typing in new string[] { "a", "<Shift>a", "5", "space", "Return", "<Shift>Left" }) {
        assert_cmpstr (new Keyboard.Shortcuts.Shortcut.parse (typing).to_gsettings (), EQ, "");
    }

    assert_cmpstr (new Keyboard.Shortcuts.Shortcut.parse ("F5").to_gsettings (), EQ, "F5");
    assert_cmpstr (new Keyboard.Shortcuts.Shortcut.parse (null).to_readable (), EQ, "Disabled");
}

private static void only_shortcuts_that_exist_are_listed () {
    var list = Keyboard.Shortcuts.ShortcutsList.get_default ().list_store;
    var keys = new GenericArray<string> ();
    for (uint i = 0; i < list.n_items; i++) {
        keys.add (((Keyboard.Shortcuts.Action) list.get_item (i)).key);
    }

    assert_true (keys.find_with_equal_func ("close", str_equal));
    assert_true (keys.find_with_equal_func ("launch-dock-1", str_equal));
    // The stand-in schemas do not have it
    assert_false (keys.find_with_equal_func ("toggle-above", str_equal));

    // Listed once, under Gala's new name
    assert_true (keys.find_with_equal_func ("switch-to-workspace-end", str_equal));
    assert_false (keys.find_with_equal_func ("switch-to-workspace-last", str_equal));
    var older = SettingsSchemaSource.get_default ().lookup ("test.older-gala.keybindings", true);
    assert_cmpstr (Keyboard.Shortcuts.ShortcutsList.new_workspace_key (older), EQ, "switch-to-workspace-last");

    var settings = Keyboard.Shortcuts.Settings.get_default ();
    assert_false (settings.valid (Keyboard.Shortcuts.Schema.COUNT, "close"));
    assert_false (settings.valid (Keyboard.Shortcuts.Schema.WM, "nothing"));
    assert_null (settings.get_val (Keyboard.Shortcuts.Schema.WM, "nothing"));
    assert_cmpstr (settings.get_val (Keyboard.Shortcuts.Schema.DOCK, "launch-dock-1").to_gsettings (), EQ, "<Super>1");
}

private static void conflicts_name_who_has_the_keys () {
    string name, group;
    var conflicts = (GLib.Settings) new GLib.Settings ("io.elementary.settings-daemon.applications");
    conflicts.set_value ("application-shortcuts", new Variant.parsed ("[(1, 'my-command', @a{sv} {}, ['<Super>m'])]"));

    assert_true (Keyboard.Shortcuts.ConflictsManager.shortcut_conflicts (
        new Keyboard.Shortcuts.Shortcut.parse ("<Super>q"), out name, out group
    ));
    assert_cmpstr (name, EQ, "Close");

    assert_true (Keyboard.Shortcuts.ConflictsManager.shortcut_conflicts (
        new Keyboard.Shortcuts.Shortcut.parse ("<Super>m"), out name, out group
    ));
    assert_cmpstr (name, EQ, "my-command");
    assert_cmpstr (group, EQ, "Custom");

    assert_true (Keyboard.Shortcuts.ConflictsManager.shortcut_conflicts (
        new Keyboard.Shortcuts.Shortcut.parse ("<Ctrl>s"), out name, out group
    ));
    assert_cmpstr (name, EQ, "Save");
    assert_cmpstr (group, EQ, "File");

    assert_false (Keyboard.Shortcuts.ConflictsManager.shortcut_conflicts (
        new Keyboard.Shortcuts.Shortcut.parse ("<Super>y"), out name, out group
    ));
}

private static void collect (Gtk.Widget root, Type type, GenericArray<Gtk.Widget> into) {
    if (root.get_type ().is_a (type)) {
        into.add (root);
    }

    for (var child = root.get_first_child (); child != null; child = child.get_next_sibling ()) {
        collect (child, type, into);
    }
}

private static GenericArray<Gtk.Widget> all (Gtk.Widget root, Type type) {
    var found = new GenericArray<Gtk.Widget> ();
    collect (root, type, found);
    return found;
}

private static bool has_label (Gtk.Widget root, string text) {
    var labels = all (root, typeof (Gtk.Label));
    for (int i = 0; i < labels.length; i++) {
        if (((Gtk.Label) labels[i]).label == text) {
            return true;
        }
    }

    return false;
}

// The list row that shows this text
private static Gtk.ListBoxRow row_with (Gtk.Widget root, string text) {
    var rows = all (root, typeof (Gtk.ListBoxRow));
    for (int i = 0; i < rows.length; i++) {
        if (has_label (rows[i], text)) {
            return (Gtk.ListBoxRow) rows[i];
        }
    }

    error ("No row shows %s", text);
}

private static Gtk.Button button_saying (Gtk.Widget root, string text) {
    var buttons = all (root, typeof (Gtk.Button));
    for (int i = 0; i < buttons.length; i++) {
        if (has_label (buttons[i], text) || ((Gtk.Button) buttons[i]).tooltip_text == text) {
            return (Gtk.Button) buttons[i];
        }
    }

    error ("No button says %s", text);
}

// The windows a case opened, closed by its tear down
private static GenericArray<Gtk.Window> shown;

private static void show (Gtk.Widget child) {
    var window = new Gtk.Window () {
        child = child,
        default_width = 900,
        default_height = 700
    };
    window.present ();
    shown.add (window);
    wait_for (() => child.get_mapped (), "the page to appear");
}

private static void release_key (Gtk.Widget row, uint keyval, Gdk.ModifierType state) {
    var controllers = row.observe_controllers ();
    for (uint i = 0; i < controllers.get_n_items (); i++) {
        var controller = controllers.get_item (i) as Gtk.EventControllerKey;
        if (controller != null) {
            controller.key_released (keyval, 0, state);
        }
    }
}

// One for the whole run, as in Settings: the shortcuts page keeps its lists in a variable outside itself
private static Keyboard.Plug shared_plug;

private static Keyboard.Plug panel_plug () {
    if (shared_plug == null) {
        shared_plug = new Keyboard.Plug ();
    }

    return shared_plug;
}

private static void the_panel_has_its_pages () {
    var plug = panel_plug ();
    var widget = plug.get_widget ();
    assert_true (plug.get_widget () == widget);
    show (widget);
    var stack = ((Marble.SettingsView) all (widget, typeof (Marble.SettingsView))[0]).stack;

    foreach (unowned var place in new string[] { "Behavior", "Input Method", "Shortcuts", "Layout" }) {
        plug.search_callback (place);
        assert_cmpstr (stack.visible_child_name, EQ, place.down ().replace (" ", ""));
    }

    plug.search_callback ("Custom Shortcuts");
    assert_cmpstr (stack.visible_child_name, EQ, "shortcuts");

    var done = false;
    plug.search.begin ("keys", (obj, res) => {
        var results = plug.search.end (res);
        assert_cmpstr (results.get ("Keyboard → Behavior → Sticky Keys"), EQ, "Behavior");
        done = true;
    });
    wait_for (() => done, "the search");
}

private static void behavior_switches_follow_the_settings () {
    var repeat = new GLib.Settings ("org.gnome.desktop.peripherals.keyboard");
    var a11y = new GLib.Settings ("org.gnome.desktop.a11y.keyboard");
    var page = new Keyboard.Behaviour.Page ();
    var switches = all (page, typeof (Gtk.Switch));
    var scales = all (page, typeof (Gtk.Scale));

    // On-screen keyboard, cursor blinking, key repeat, sticky, slow and bounce keys, in that order
    ((Gtk.Switch) switches[2]).active = false;
    assert_false (repeat.get_boolean ("repeat"));
    assert_false (scales[2].sensitive || scales[3].sensitive);
    assert_true (scales[0].sensitive);
    a11y.set_boolean ("stickykeys-enable", true);
    assert_true (((Gtk.Switch) switches[3]).active);
    repeat.set_uint ("delay", 700);
    var found = false;
    for (int i = 0; i < scales.length; i++) {
        found = found || ((Gtk.Scale) scales[i]).get_value () == 700;
    }

    assert_true (found);
}

private static void layouts_can_be_reordered_and_removed () {
    var settings = Keyboard.SourceSettings.get_instance ();
    settings.add_layout (Keyboard.InputSource.new_xkb ("us", null));
    settings.add_layout (Keyboard.InputSource.new_xkb ("fr", null));
    var display = new Keyboard.LayoutPage.Display ();

    var french = row_with (display, "French");
    assert_false (button_saying (french, "Move down").sensitive);
    button_saying (french, "Move up").clicked ();
    assert_cmpstr (sources_setting (), EQ, "[('xkb', 'fr'), ('xkb', 'us')]");
    button_saying (row_with (display, "French"), "Move down").clicked ();
    assert_cmpstr (sources_setting (), EQ, "[('xkb', 'us'), ('xkb', 'fr')]");

    button_saying (row_with (display, "French"), "Remove").clicked ();
    assert_cmpstr (sources_setting (), EQ, "[('xkb', 'us')]");
    assert_cmpuint (all (display, typeof (Gtk.ListBoxRow)).length, EQ, 1);
}

private static void layout_options_write_xkb_options () {
    var sources = new GLib.Settings ("org.gnome.desktop.input-sources");
    var behavior = new GLib.Settings ("io.elementary.desktop.wm.behavior");
    behavior.set_string ("overlay-action", "com.oculusdesktop.wingpanel --toggle-indicator=app-launcher");
    var page = new Keyboard.LayoutPage.Page ();

    var combos = all (page, typeof (Gtk.ComboBoxText));
    var changed = 0;
    for (int i = 0; i < combos.length; i++) {
        var combo = (Gtk.ComboBoxText) combos[i];
        if (combo.set_active_id ("compose:menu")) {
            changed++;
        }
    }

    assert_cmpint (changed, EQ, 1);
    assert_cmpstr (string.joinv (" ", sources.get_strv ("xkb-options")), EQ, "compose:menu");

    // The key that opens the menu
    var overlay = (Gtk.ComboBoxText) null;
    for (int i = 0; i < combos.length; i++) {
        var combo = (Gtk.ComboBoxText) combos[i];
        if (combo.get_active_text () == "Applications Menu") {
            overlay = combo;
        }
    }

    assert_nonnull (overlay);
    overlay.active = 0;
    assert_cmpstr (behavior.get_string ("overlay-action"), EQ, "");
    overlay.active = 1;
    assert_true (behavior.get_string ("overlay-action").has_suffix ("app-launcher"));
}

private static void shortcut_rows_disable_reset_and_capture () {
    var keys = new GLib.Settings ("org.gnome.desktop.wm.keybindings");
    var plug = panel_plug ();
    show (plug.get_widget ());
    plug.search_callback ("Shortcuts");
    var page = (Keyboard.Shortcuts.Page) all (plug.get_widget (), typeof (Keyboard.Shortcuts.Page))[0];
    wait_for (() => has_label (page, "Close"), "the shortcuts");

    var close = row_with (page, "Close");
    assert_true (has_label (close, "Q"));
    var menu = (Gtk.MenuButton) all (close, typeof (Gtk.MenuButton))[0];
    button_saying (menu.popover, "Disable").clicked ();
    assert_cmpstr (keys.get_strv ("close")[0], EQ, "");
    assert_true (has_label (close, "Disabled"));
    button_saying (menu.popover, "Reset to Default").clicked ();
    assert_cmpstr (keys.get_strv ("close")[0], EQ, "<Super>q");

    button_saying (menu.popover, "Set New Shortcut").clicked ();
    assert_true (has_label (close, "Enter new shortcut…"));
    release_key (close, Gdk.Key.y, Gdk.ModifierType.SUPER_MASK);
    assert_cmpstr (keys.get_strv ("close")[0], EQ, "<Super>y");

    // Keys already in use are refused
    button_saying (menu.popover, "Set New Shortcut").clicked ();
    release_key (close, Gdk.Key.h, Gdk.ModifierType.SUPER_MASK);
    assert_cmpstr (keys.get_strv ("close")[0], EQ, "<Super>y");
    var windows = Gtk.Window.list_toplevels ();
    var refused = false;
    foreach (var toplevel in windows) {
        if (toplevel is Granite.MessageDialog) {
            refused = true;
            assert_true (((Granite.MessageDialog) toplevel).secondary_text.contains ("Hide"));
            toplevel.destroy ();
        }
    }

    assert_true (refused);
}

private static void custom_shortcuts_are_listed_and_removed () {
    var settings = new GLib.Settings ("io.elementary.settings-daemon.applications");
    settings.set_value ("application-shortcuts", new Variant.parsed (
        "[(1, 'run-backup', @a{sv} {}, ['<Super>u']), (0, 'org.example.Editor.desktop', @a{sv} {}, @as [])]"
    ));
    var list = new Keyboard.Shortcuts.CustomShortcutListBox ();
    show (list);
    var command = row_with (list, "run-backup");
    assert_true (has_label (command, "U"));
    assert_true (has_label (row_with (list, "Editor"), "Disabled"));

    var menu = (Gtk.MenuButton) all (command, typeof (Gtk.MenuButton))[0];
    button_saying (menu.popover, "Set New Shortcut").clicked ();
    release_key (command, Gdk.Key.j, Gdk.ModifierType.SUPER_MASK);
    assert_true (settings.get_value ("application-shortcuts").print (false).contains ("<Super>j"));
    button_saying (menu.popover, "Disable").clicked ();
    assert_false (settings.get_value ("application-shortcuts").print (false).contains ("<Super>j"));
    button_saying (menu.popover, "Remove").clicked ();
    assert_cmpuint ((uint) settings.get_value ("application-shortcuts").n_children (), EQ, 1);
}

private static string fake_log () {
    string contents = "";
    try {
        FileUtils.get_contents (Environment.get_variable ("HOME") + "/calls", out contents);
    } catch (Error e) {
        return "";
    }

    return contents;
}

// systemctl and oculus-myna-models, writing down what they were asked, slowly while ~/slow exists
private static void install_fake_programs () {
    var bin = Environment.get_variable ("HOME") + "/bin";
    DirUtils.create_with_parents (bin, 0755);
    string[,] programs = {
        { "systemctl", "#!/bin/sh\necho \"systemctl $*\" >> \"$HOME/calls\"\n[ \"$2\" = is-enabled ] && echo disabled\n" +
            "[ -f \"$HOME/slow\" ] && sleep 0.5\nexit 0\n" },
        { "oculus-myna-models", "#!/bin/sh\necho \"models $*\" >> \"$HOME/calls\"\n" +
            "if [ \"$1\" = status ]; then [ -f \"$HOME/models\" ] && echo '{\"complete\": true}' || echo '{\"complete\": false}'; exit 0; fi\n" +
            "if [ \"$2\" = --metered-ok ]; then [ -f \"$HOME/slow\" ] && sleep 0.5; touch \"$HOME/models\"; echo '{\"fraction\": 1.0}'; exit 0; fi\n" +
            "echo '{\"metered\": true, \"megabytes\": 512}'; exit 1\n" }
    };
    for (int i = 0; i < programs.length[0]; i++) {
        var path = bin + "/" + programs[i, 0];
        try {
            FileUtils.set_contents (path, programs[i, 1]);
        } catch (Error e) {
            error ("%s", e.message);
        }

        FileUtils.chmod (path, 0755);
    }

    Environment.set_variable ("PATH", bin + ":" + Environment.get_variable ("PATH"), true);
}

private static void dictation_asks_before_a_metered_download () {
    assert_true (Keyboard.Dictation.Page.available ());
    var page = new Keyboard.Dictation.Page ();
    wait_for (() => fake_log ().contains ("is-enabled"), "the service state");

    var on = (Gtk.Switch) all (page, typeof (Gtk.Switch))[0];
    on.active = true;
    wait_for (() => has_label (page, "You're on a metered connection. The speech models are about 512 MB."),
              "the metered warning");
    assert_false (on.active);
    assert_false (fake_log ().contains ("enable --now"));

    button_saying (page, "Download Anyway").clicked ();
    wait_for (() => fake_log ().contains ("enable --now myna.service myna-server.service"), "dictation to start");
    assert_true (fake_log ().contains ("models install --metered-ok"));
    assert_true (on.active);

    on.active = false;
    wait_for (() => fake_log ().contains ("disable --now"), "dictation to stop");
}

private static int logged (string call) {
    return fake_log ().split (call).length - 1;
}

// What the switch is set to when the work it started finishes is what happens
private static void dictation_follows_a_switch_moved_while_busy () {
    var home = Environment.get_variable ("HOME");
    var checks = logged ("is-enabled");
    var page = new Keyboard.Dictation.Page ();
    wait_for (() => logged ("is-enabled") > checks, "the service state");
    var on = (Gtk.Switch) all (page, typeof (Gtk.Switch))[0];
    on.active = true;
    wait_for (() => has_label (page, "You're on a metered connection. The speech models are about 512 MB."),
              "the metered warning");

    var slow = home + "/slow";
    try {
        FileUtils.set_contents (slow, "");
    } catch (Error e) {
        error ("%s", e.message);
    }

    // Off while the models download: nothing is started
    var enabled = logged ("enable --now");
    var downloads = logged ("install --metered-ok");
    button_saying (page, "Download Anyway").clicked ();
    wait_for (() => logged ("install --metered-ok") > downloads, "the download");
    on.active = false;
    wait_for (() => !has_label (page, "Downloading the speech models. This happens once."), "the download to end");
    assert_cmpint (logged ("enable --now"), EQ, enabled);
    assert_false (on.active);

    // Off while the services start: they are stopped again
    var disabled = logged ("disable --now");
    on.active = true;
    wait_for (() => logged ("enable --now") > enabled, "dictation to start");
    on.active = false;
    wait_for (() => logged ("disable --now") > disabled, "dictation to stop again");

    // On again while they stop: they are started again
    enabled = logged ("enable --now");
    on.active = true;
    wait_for (() => logged ("enable --now") > enabled, "dictation to start again");
    assert_true (on.active);
    FileUtils.remove (slow);
    wait_for (() => !has_label (page, "Starting dictation…"), "dictation to have started");
}

// The stand-in schemas the cases change
private const string[] CHANGED_SCHEMAS = {
    "org.gnome.desktop.input-sources", "org.freedesktop.ibus.general", "org.gnome.desktop.wm.keybindings",
    "io.elementary.desktop.wm.behavior", "io.elementary.settings-daemon.applications",
    "org.gnome.desktop.a11y.keyboard", "org.gnome.desktop.peripherals.keyboard"
};

// The fixture of every case: default settings before and after, and no window left open
private static void case_up () {
    foreach (unowned var id in CHANGED_SCHEMAS) {
        var settings = new GLib.Settings (id);
        string[] keys = settings.settings_schema.list_keys ();
        foreach (unowned var key in keys) {
            settings.reset (key);
        }
    }

    shown = new GenericArray<Gtk.Window> ();
}

private static void case_down () {
    for (int i = 0; i < shown.length; i++) {
        // The shared panel's widget outlives the window it was shown in
        shown[i].child = null;
        shown[i].destroy ();
    }

    case_up ();
}

private static void remove_tree (string path) {
    if (FileUtils.test (path, FileTest.IS_DIR) && !FileUtils.test (path, FileTest.IS_SYMLINK)) {
        try {
            var dir = Dir.open (path);
            unowned string? name;
            while ((name = dir.read_name ()) != null) {
                remove_tree (Path.build_filename (path, name));
            }
        } catch (FileError e) {
            error ("%s", e.message);
        }
    }

    FileUtils.remove (path);
}

// The dictation cases also have stand-in programs, first on PATH, and none of an earlier case's traces
private static string original_path;

private static void dictation_up () {
    case_up ();
    original_path = Environment.get_variable ("PATH");
    install_fake_programs ();
}

private static void dictation_down () {
    Environment.set_variable ("PATH", original_path, true);
    var home = Environment.get_variable ("HOME");
    foreach (unowned var name in new string[] { "bin", "calls", "models", "slow" }) {
        remove_tree (home + "/" + name);
    }

    case_down ();
}

private static void add_case (string path, owned TestFixtureFunc test) {
    var parts = path.split ("/");
    var suite = new TestSuite (parts[1]);
    if (parts[1] == "dictation") {
        suite.add (new TestCase (parts[2], dictation_up, (owned) test, dictation_down));
    } else {
        suite.add (new TestCase (parts[2], case_up, (owned) test, case_down));
    }

    TestSuite.get_root ().add_suite ((owned) suite);
}

public static int main (string[] args) {
    string home;
    if (!set_up (ref args, out home)) {
        return 77;
    }

    Keyboard.Plug.ibus_general_settings = new GLib.Settings ("org.freedesktop.ibus.general");

    Gtk.init ();
    Adw.init ();
    Granite.init ();
    Test.add_func ("/input-source/round-trip", input_sources_round_trip);
    add_case ("/source-settings/layouts", layouts_are_kept_in_the_settings);
    add_case ("/source-settings/outside-changes", changes_from_outside_are_read);
    add_case ("/xkb-modifier/options", xkb_options_keep_each_other);
    add_case ("/xkb-layouts/names", layout_names_come_from_the_rules);
    add_case ("/shortcut/parse", shortcuts_parse_and_read_back);
    add_case ("/shortcuts/list", only_shortcuts_that_exist_are_listed);
    add_case ("/shortcuts/conflicts", conflicts_name_who_has_the_keys);
    add_case ("/plug/pages", the_panel_has_its_pages);
    add_case ("/behavior/bindings", behavior_switches_follow_the_settings);
    add_case ("/layout/display", layouts_can_be_reordered_and_removed);
    add_case ("/layout/options", layout_options_write_xkb_options);
    add_case ("/shortcuts/rows", shortcut_rows_disable_reset_and_capture);
    add_case ("/shortcuts/custom", custom_shortcuts_are_listed_and_removed);
    add_case ("/dictation/metered", dictation_asks_before_a_metered_download);
    add_case ("/dictation/switch-while-busy", dictation_follows_a_switch_moved_while_busy);
    var result = Test.run ();
    remove_tree (home);
    return result;
}
