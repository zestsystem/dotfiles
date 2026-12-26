# keyring-unlock-setup <age public key for the recovery copy>
# Gives the login keyring a new random password, sealed to this computer. Undoes itself when a step fails.
# Asks for the keyring's current password (normally the login password), or reads it from a pipe.
recovery=${1:?give the age public key for the recovery copy}
folder=$HOME/.local/share/keyring-unlock
keyring=$HOME/.local/share/keyrings/login.keyring
if [ -e "$folder/password.cred" ]; then
    echo "This computer is already set up: $folder" >&2
    exit 1
fi
umask 077
mkdir -p "$folder"
work=$(mktemp -d "$XDG_RUNTIME_DIR/keyring-unlock.XXXXXX") # memory only, never on the disk
old=$work/old
changed=
# shellcheck disable=SC2329 # runs on exit
finish() {
    code=$?
    if [ "$code" -ne 0 ]; then
        systemctl --user stop keyring-unlock.service || true
        if [ -n "$changed" ]; then
            OLD=$work/new NEW=$old keyring-unlock change && echo "Undone: the keyring has its old password again." >&2
        fi
        rm -f "$folder/password.cred" "$folder/recovery.age"
    fi
    rm -r "$work"
    exit "$code"
}
trap finish EXIT

if [ -t 0 ]; then printf 'Login password: ' >&2; fi
IFS= read -rs password || [ -n "$password" ]
printf '%s' "$password" >"$old"
if [ -t 0 ]; then echo >&2; fi

head -c 32 /dev/urandom | base64 -w0 >"$work/new"
systemd-creds --user --name=password encrypt "$work/new" "$work/password.cred"
systemd-creds --user --name=password decrypt "$work/password.cred" - | cmp - "$work/new"
age --encrypt --recipient "$recovery" --output "$folder/recovery.age" "$work/new" 2>/dev/null
cp "$keyring" "$folder/login.keyring.before"

if ! OLD=$old NEW=$work/new keyring-unlock change 2>/dev/null; then
    echo "That isn't the keyring's password. Nothing changed." >&2
    exit 1
fi
changed=1
mv "$work/password.cred" "$folder/password.cred"

# Prove it: restart the keyring, which locks it, and let the service open it.
systemctl --user restart keyring-unlock.service
sleep 1
locked() {
    busctl --user get-property org.freedesktop.secrets /org/freedesktop/secrets/collection/login \
        org.freedesktop.Secret.Collection Locked
}
owner() {
    busctl --user call org.freedesktop.DBus / org.freedesktop.DBus GetConnectionUnixProcessID s org.freedesktop.secrets |
        cut -d' ' -f2
}
before=$(owner)
kill "$before"
for _ in 1 2 3 4 5 6 7 8 9 10; do
    sleep 1
    if [ "$(owner)" != "$before" ] && [ "$(locked)" = "b false" ]; then
        echo "Done: the keyring restarted and opened by itself."
        exit 0
    fi
done
echo "The keyring didn't open by itself." >&2
exit 1
