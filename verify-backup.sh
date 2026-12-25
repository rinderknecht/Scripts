#!/bin/sh

# IMPORTANT: Run once in a while the following command:
# $ verify-backup.sh --checksum
#
# Exit status: 0 = match, 1 = differences, 2 = could not verify

HOME=/home/rinderkn
prefix=/run/media/rinderkn/Backup
snap=$prefix/snapshot.00

. /home/rinderkn/git/Scripts/backup-items.sh

# Pass --checksum as the first argument for a content comparison (slow).
extra=$1

mountpoint -q "$prefix" || { echo "ERROR: $prefix not mounted" >&2; exit 2; }
[ -d "$snap" ] || { echo "ERROR: no $snap" >&2; exit 2; }

differ=0
trouble=0
for item in $MAIN $CONF; do
    src=$HOME/$item
    if [ ! -e "$src" ] && [ ! -L "$src" ]; then
        echo "MISSING SOURCE: $src"
        trouble=1
        continue
    fi

    # Files that applications rewrite constantly: not verified.
    case $item in
        .thunderbird)
            set -- --exclude='/Crash Reports/' \
                   --exclude='*.msf' \
                   --exclude='*.sqlite-shm' \
                   --exclude='/*/lock' \
                   --exclude='/*/.parentlock' \
                   --exclude='/*/ImapMail/' \
                   --exclude='/*/crashes/' \
                   --exclude='/*/datareporting/' \
                   --exclude='/*/security_state/' \
                   --exclude='/*/storage/' \
                   --exclude='/*/storage.sqlite' \
                   --exclude='/*/permissions.sqlite' \
                   --exclude='/*/bounce-tracking-protection.sqlite' \
                   --exclude='/*/global-messages-db.sqlite' \
                   --exclude='/*/session*.json*' \
                   --exclude='/*/addons.json' \
                   --exclude='/*/folderCache.json' \
                   --exclude='/*/folderTree.json' \
                   --exclude='/*/AlternateServices.bin' \
                   --exclude='/*/prefs.js' \
                   --exclude='/*/training.dat' \
                   --exclude='/*/traits.dat' \
                   --exclude='/*/virtualFolders.dat' \
                   --exclude='/*/Mail/Local Folders/Junk' ;;
        .config)
            set -- --exclude='/google-chrome/' \
                   --exclude='/spotify/' \
                   --exclude='/dconf/user' ;;
        *)
            set -- ;;
    esac

    if [ -d "$src" ] && [ ! -L "$src" ]; then
        out=$(rsync -aHAXn --numeric-ids --delete -i $extra "$@" \
              "$src/" "$snap/$item/" 2>&1)
    else
        out=$(rsync -aHAXn --numeric-ids -i $extra "$src" "$snap/" 2>&1)
    fi
    rc=$?

    # Timestamp-only changes with nothing to transfer are harmless.
    out=$(printf '%s\n' "$out" | grep -v '^\.[df]\.\.t\.\.\.\.\.\. ')
    if [ "$rc" -ne 0 ]; then
        trouble=1
        echo "=== $item (rsync failed with status $rc)"
        printf '%s\n' "$out"
    elif [ -n "$out" ]; then
        differ=1
        echo "=== $item"
        printf '%s\n' "$out"
    fi
done

# Compare bookmarks by content, ignoring timestamps.
for f in "$HOME"/.config/google-chrome/*/Bookmarks; do
    [ -f "$f" ] || continue
    rel=${f#"$HOME"/}
    a=$(grep -v '"date_last_used"' "$f")
    b=$(grep -v '"date_last_used"' "$snap/$rel")
    [ "$a" = "$b" ] || { echo "DIFFERS: $rel"; differ=1; }
done

[ "$trouble" -eq 1 ] && exit 2
[ "$differ" -eq 1 ] && exit 1
echo "All checked items match snapshot.00."
exit 0
