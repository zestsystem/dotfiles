"""Opens the login keyring whenever it is locked: at start-up, and again when the keyring program restarts.

  keyring-unlock.py watch    keep it open (the service)
  keyring-unlock.py change   give the keyring a new password: old one in $OLD, new one in $NEW (files)

The password comes from systemd's credential folder, sealed to this computer. It is never printed or passed as an argument.
"""

import os
import sys

from gi.repository import Gio, GLib

NAME = "org.freedesktop.secrets"
ROOT = "/org/freedesktop/secrets"
LOGIN = ROOT + "/collection/login"
SERVICE = "org.freedesktop.Secret.Service"
MASTER = "org.gnome.keyring.InternalUnsupportedGuiltRiddenInterface"
RETRY_SECONDS = (1, 2, 5, 15, 60)

bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
password_file = os.path.join(os.environ.get("CREDENTIALS_DIRECTORY", ""), "password")
retries = 0


def call(path, interface, method, args, timeout=10_000):
    return bus.call_sync(NAME, path, interface, method, args, None, Gio.DBusCallFlags.NONE, timeout, None).unpack()


def is_locked():
    args = GLib.Variant("(ss)", ("org.freedesktop.Secret.Collection", "Locked"))
    return call(LOGIN, "org.freedesktop.DBus.Properties", "Get", args)[0]


def secret(session, path):
    with open(path, "rb") as file:
        return (session, b"", file.read(), "text/plain")


def with_master(method, *paths):
    session = call(ROOT, SERVICE, "OpenSession", GLib.Variant("(sv)", ("plain", GLib.Variant("s", ""))))[1]
    secrets = tuple(secret(session, path) for path in paths)
    call(ROOT, MASTER, method, GLib.Variant("(o" + "(oayays)" * len(secrets) + ")", (LOGIN, *secrets)))
    call(session, "org.freedesktop.Secret.Session", "Close", None)


def keep_open(*_):
    global retries
    try:
        if is_locked():
            with_master("UnlockWithMasterPassword", password_file)
            if is_locked():
                raise RuntimeError("the keyring is still locked")
            print("The keyring was locked. Opened it.", flush=True)
        retries = 0
    except (GLib.Error, OSError, RuntimeError) as error:
        wait = RETRY_SECONDS[min(retries, len(RETRY_SECONDS) - 1)]
        retries += 1
        print(f"Couldn't open the keyring, trying again in {wait} s: {error}", file=sys.stderr, flush=True)
        GLib.timeout_add_seconds(wait, keep_open)
    return GLib.SOURCE_REMOVE


def watch():
    Gio.bus_watch_name_on_connection(bus, NAME, Gio.BusNameWatcherFlags.AUTO_START, keep_open, keep_open)
    bus.signal_subscribe(NAME, SERVICE, "CollectionChanged", ROOT, None, Gio.DBusSignalFlags.NONE, keep_open)
    GLib.MainLoop().run()


if __name__ == "__main__":
    if sys.argv[1:] == ["watch"]:
        watch()
    elif sys.argv[1:] == ["change"]:
        with_master("ChangeWithMasterPassword", os.environ["OLD"], os.environ["NEW"])
    else:
        sys.exit(__doc__)
