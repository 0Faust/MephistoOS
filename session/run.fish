#!/usr/bin/env fish
# Run MephistoOS stage 3 in a nested Umbriel window on the current Wayland
# session.  Everything lives under a fresh HOME/XDG tree; the host session,
# its niri config and the angelos profile are only read, never written.

# Keep the flags: argparse rewrites $argv, and the private-bus re-exec needs them.
set -l original_argv $argv
argparse -n (status basename) 'screenshot=' 'keep' 'headless' 'windows=' 'stage3-check=' 'stage4b-check=' -- $argv
or exit 1
set -l script (realpath (status filename))
set -l repo (realpath (dirname $script)/..)
set -l umbriel $MEPHISTO_UMBRIEL
if test -z "$umbriel"
    if command -q umbriel
        set umbriel (command -s umbriel)
    else if test -x $HOME/umbriel-current/build/umbriel
        set umbriel $HOME/umbriel-current/build/umbriel
    else
        set umbriel $HOME/umbriel-ae24886b/build/umbriel
    end
end

if not test -x $umbriel
    echo "Umbriel не найден: $umbriel" >&2
    echo "Задайте MEPHISTO_UMBRIEL=/путь/к/umbriel или соберите чистый ae24886b." >&2
    exit 1
end
set -gx MEPHISTO_UMBRIEL $umbriel
if not command -q qs
    echo "Не найден Quickshell (qs)." >&2
    exit 1
end
if not command -q python3
    echo "Не найден python3." >&2
    exit 1
end

# Quickshell and portals expect a session bus.  Re-exec once inside one so
# the compositor, the adapter and the shell share the same bus.
# Always start a private session bus.  The host bus already has a notification
# server and the user's own shell; the nested demo must not share it.
if not set -q _MEPHISTO_PRIVATE_BUS
    set -gx _MEPHISTO_PRIVATE_BUS 1
    exec env -u DBUS_SESSION_BUS_ADDRESS dbus-run-session -- (status fish-path) -- $script $original_argv
end

if not set -q XDG_RUNTIME_DIR
    echo "Нет XDG_RUNTIME_DIR." >&2
    exit 1
end

set -l parent_socket "(headless 1920x1080)"
if not set -q _flag_headless
    if not set -q WAYLAND_DISPLAY
        echo "Нет WAYLAND_DISPLAY: запустите из графической сессии." >&2
        exit 1
    end
    set parent_socket $WAYLAND_DISPLAY
    if not string match -q '/*' -- $parent_socket
        set parent_socket "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY"
    end
    if not test -S $parent_socket
        echo "Родительский Wayland-сокет не найден: $parent_socket" >&2
        exit 1
    end
end

set -l host_home $HOME
set -l session (mktemp -d "$HOME/mephisto-session.XXXXXX")
mkdir -p $session/home $session/run $session/state $session/data $session/cache
chmod 700 $session $session/run

# Copy the live AngelOS profile into the temporary HOME (read-only source,
# no secrets).  Absolute wallpaper paths keep working because they point at
# the real Pictures folder.
python3 $repo/session/copy_config.py --nested $host_home $session/home

set -gx HOME $session/home
set -gx XDG_RUNTIME_DIR $session/run
set -gx XDG_CONFIG_HOME $session/home/.config
set -e NIRI_SOCKET
set -gx DBUS_SYSTEM_BUS_ADDRESS unix:path=$session/run/unavailable-system-bus
set -gx MEPHISTO_SHELL $repo/shell
# copy_config.py writes the nested profile into ~/.config/angelos; point the
# shell at it so the nested session uses the copied profile and plugins.
set -gx MEPHISTO_CONFIG_DIR $session/home/.config/angelos
set -gx MEPHISTO_STATE_DIR $session/home/.local/state/angelos
set -gx MEPHISTO_CACHE_DIR $session/home/.cache/angelos
set -gx MEPHISTO_CLIPBOARD_DIR $MEPHISTO_STATE_DIR/clipboard
set -gx XDG_STATE_HOME $session/state
set -gx XDG_DATA_HOME $session/data
set -gx XDG_CACHE_HOME $session/cache
# fontconfig reads user fonts from $XDG_DATA_HOME/fonts when that is set, so
# put the copied pixel fonts there as well as in ~/.local/share/fonts.
if test -d $session/home/.local/share/fonts
    mkdir -p $session/data/fonts
    cp -a $session/home/.local/share/fonts/. $session/data/fonts/
end
if command -q fc-cache
    fc-cache -f >/dev/null 2>&1
end
# Install the built-in AngelOS plugins that the live profile does not carry.
if test -d $repo/shell/plugins
    cp -rn $repo/shell/plugins/. $session/home/.config/angelos/plugins/
end
set -gx XDG_SESSION_TYPE wayland
set -gx XDG_CURRENT_DESKTOP MephistoOS
set -gx GDK_BACKEND wayland
set -gx QT_QPA_PLATFORM wayland
# Nested outputs have no physical keyboard, so Umbriel reports no layouts.
# Mirror the session config for the bar's RU indicator.
set -gx MEPHISTO_KEYBOARD_LAYOUTS ru,us
set -gx MEPHISTO_KEYBOARD_INDEX 0
# Nested demo: power, sleep, logout, lock and maintenance never touch the host.
set -gx MEPHISTO_NESTED 1
set -l private_apps (python3 $repo/session/preview_policy.py $host_home/.config/angelos/privacy.json $repo/session/umbriel.toml $session/umbriel.toml)
or exit 1
set -gx MEPHISTO_PRIVATE_APPS $private_apps

echo "MephistoOS stage 3"
echo "  Umbriel: $umbriel"
echo "  Сессия:  $session"
echo "  Родительский Wayland: $parent_socket"

# The clean build links wlroots 0.20; keep a private copy for the beta system.
set -l umbriel_lib ""
if set -q MEPHISTO_UMBRIEL_LIB
    set umbriel_lib $MEPHISTO_UMBRIEL_LIB
else if string match -q "$host_home/umbriel-*/build/umbriel" -- $umbriel; and test -d $host_home/mephisto-build-deps/wlroots020/usr/lib
    set umbriel_lib $host_home/mephisto-build-deps/wlroots020/usr/lib
    if set -q LD_LIBRARY_PATH
        set umbriel_lib "$umbriel_lib:$LD_LIBRARY_PATH"
    end
end
if test -n "$umbriel_lib"
    set -gx MEPHISTO_UMBRIEL_LIB $umbriel_lib
end
if set -q _flag_headless
    set -gx MEPHISTO_HEADLESS 1
    env LD_LIBRARY_PATH=$umbriel_lib WLR_BACKENDS=headless WLR_RENDERER=pixman \
        $umbriel -c $session/umbriel.toml >$session/compositor.log 2>&1 &
else
    env LD_LIBRARY_PATH=$umbriel_lib WAYLAND_DISPLAY=$parent_socket WLR_BACKENDS=wayland \
        $umbriel -c $session/umbriel.toml >$session/compositor.log 2>&1 &
end
set -l compositor $last_pid

set -l sock ""
for i in (seq 120)
    if not kill -0 $compositor 2>/dev/null
        echo "Umbriel завершился при запуске. Лог: $session/compositor.log" >&2
        tail -n 20 $session/compositor.log >&2
        exit 1
    end
    set -l matches $XDG_RUNTIME_DIR/umbriel-*.sock
    for candidate in $matches
        if test -S $candidate
            set sock $candidate
            break
        end
    end
    if test -n "$sock"
        break
    end
    sleep 0.1
end
if test -z "$sock"
    echo "Umbriel не создал IPC-сокет за 12 секунд. Лог: $session/compositor.log" >&2
    kill $compositor 2>/dev/null
    exit 1
end

set -l sock_name (basename $sock)
set -gx WAYLAND_DISPLAY (string replace -r '^umbriel-(.*)\.sock$' '$1' $sock_name)
set -gx UMBRIEL_SOCKET $sock
if test -z "$WAYLAND_DISPLAY"
    echo "Не удалось определить Wayland display из $sock" >&2
    kill $compositor 2>/dev/null
    exit 1
end
echo "  Вложенный display: $WAYLAND_DISPLAY"

set -gx MEPHISTO_ADAPTER_DIR $session/state/mephistoos-adapter
set -gx MEPHISTO_ADAPTER_SOCKET $MEPHISTO_ADAPTER_DIR/control.sock
python3 $repo/adapter/mephisto_adapter.py >>$session/adapter.log 2>&1 &
set -l adapter $last_pid

for i in (seq 50)
    if test -S $MEPHISTO_ADAPTER_SOCKET
        break
    end
    if not kill -0 $adapter 2>/dev/null
        echo "Адаптер завершился. Лог: $session/adapter.log" >&2
        tail -n 20 $session/adapter.log >&2
        kill $compositor 2>/dev/null
        exit 1
    end
    sleep 0.1
end
if not test -S $MEPHISTO_ADAPTER_SOCKET
    echo "Адаптер не создал control.sock за 5 секунд. Лог: $session/adapter.log" >&2
    kill $adapter $compositor 2>/dev/null
    exit 1
end

env QML_DISABLE_DISK_CACHE=1 qs -p $repo/shell >$session/shell.log 2>&1 &
set -l shell $last_pid

function stop_session --on-signal INT --on-signal TERM
    test -n "$shell" && kill $shell 2>/dev/null
    test -n "$adapter" && kill $adapter 2>/dev/null
    test -n "$compositor" && kill $compositor 2>/dev/null
    exit 130
end

sleep 2
if not kill -0 $shell 2>/dev/null
    echo "Quickshell завершился. Лог: $session/shell.log" >&2
    tail -n 40 $session/shell.log >&2
    kill $adapter $compositor 2>/dev/null
    exit 1
end

if set -q _flag_stage3_check
    env MEPHISTO_UMBRIEL=$umbriel LD_LIBRARY_PATH=$umbriel_lib python3 $repo/probes/stage3.py $_flag_stage3_check
    set -l result $status
    kill $shell $adapter $compositor 2>/dev/null
    exit $result
end

if set -q _flag_stage4b_check
    env MEPHISTO_UMBRIEL=$umbriel MEPHISTO_SHELL_LOG=$session/shell.log LD_LIBRARY_PATH=$umbriel_lib python3 $repo/probes/stage4b.py $_flag_stage4b_check
    set -l result $status
    kill $shell $adapter $compositor 2>/dev/null
    exit $result
end

if set -q _flag_screenshot
    set -l shots (realpath -m $_flag_screenshot)
    mkdir -p $shots
    echo "  Скриншоты: $shots"
    if set -q _flag_windows
        for i in (seq $_flag_windows)
            python3 $repo/adapter/mephisto-ctl.py action spawn --command foot >/dev/null 2>&1
            sleep 1
        end
    end
    # Give the sysmon helper scripts time to fill GPU, VRAM and the process list.
    sleep 6
    if command -q grim
        grim $shots/classic.png
        python3 $repo/adapter/mephisto-ctl.py theme relic >/dev/null
        sleep 1
        grim $shots/relic.png
        python3 $repo/adapter/mephisto-ctl.py theme mephisto >/dev/null
        sleep 1
        grim $shots/mephisto.png
        python3 $repo/adapter/mephisto-ctl.py theme classic >/dev/null
        echo "  Снято: classic.png, relic.png, mephisto.png"
    else
        echo "  grim не найден; скриншоты не сняты." >&2
    end
    if not set -q _flag_keep
        kill $shell $adapter $compositor 2>/dev/null
        echo "  Сессия завершена. Логи и state остались в $session"
        exit 0
    end
end

echo "  Адаптер: $MEPHISTO_ADAPTER_SOCKET"
echo "  Логи:    $session/{compositor,adapter,shell}.log"
echo "  Клавиши: Mod+Return foot · Mod+Q close · Mod+1..4 workspace · Mod+Shift+1..4 move · F8 switch · F9 overview · Mod+Escape quit"
echo "  Закройте вложенное окно или нажмите Ctrl+C, чтобы завершить."
wait $shell
set -l shell_status $status
kill $adapter $compositor 2>/dev/null
exit $shell_status
