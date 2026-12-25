# Built only for `meson test`
# Stand-ins for the schemas of the desktop, and the panel's own
test_schemas = custom_target('test-schemas',
    input: [files('fixtures' / 'desktop.gschema.xml'), meson.project_source_root() / 'data' / 'keyboard.gschema.xml'],
    output: 'gschemas.compiled',
    command: [find_program('sh'), '-c', 'cp "$1" "$2" "$0" && glib-compile-schemas "$0"', '@OUTDIR@', '@INPUT@'],
    build_by_default: false
)

test_env = environment()
test_env.set('GSETTINGS_BACKEND', 'memory')
test_env.set('GSETTINGS_SCHEMA_DIR', meson.current_build_dir())
test_env.set('XKB_CONFIG_ROOT', meson.current_source_dir() / 'fixtures' / 'xkb')
# Never the machine's own input method or system services
test_env.set('IBUS_ADDRESS', 'unix:path=/nonexistent')
test_env.set('DBUS_SYSTEM_BUS_ADDRESS', 'unix:path=/nonexistent')

# The program is declared in the top meson.build
test('panel', test_program, env: test_env, depends: test_schemas, timeout: 120)
