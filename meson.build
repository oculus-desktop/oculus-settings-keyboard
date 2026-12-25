project(
    'keyboard',
    'vala', 'c',
    version: '27.0'
)

gettext_name = 'com.oculusdesktop.settings.' + meson.project_name()
gnome = import('gnome')
i18n = import('i18n')

prefix = get_option('prefix')
datadir = join_paths(prefix, get_option('datadir'))
libdir = join_paths(prefix, get_option('libdir'))

add_project_arguments(
    '-DGETTEXT_PACKAGE="@0@"'.format(gettext_name),
    '-DG_LOG_DOMAIN="@0@"'.format(gettext_name),
    language:'c'
)


add_project_arguments(
    ['--vapidir', join_paths(meson.current_source_dir(), 'vapi')],
    language: 'vala'
)

gresources = gnome.compile_resources(
    'gresources', join_paths ('data', 'gresource.xml'),
    source_dir: 'data',
    c_name: 'as'
)

subdir('data')
subdir('src')

# The tests compile the panel's own sources. Declared here: two of them are both called Utils.vala, and only from
# above src/ does Meson keep them apart
test_program = executable(
    'test-panel',
    'tests' / 'panel-test.vala',
    plug_files, config_file, gresources,
    dependencies: plug_deps,
    build_by_default: false
)
subdir('tests')
subdir('po')

gnome.post_install(glib_compile_schemas: true)
