#!/bin/zsh
# Uninstall ghostty-claude-restore: stops the autosave timer and removes
# cc-save and cc-restore. Your saves are left in place (see the last line).
#
#   ./uninstall.sh            uninstall
#   ./uninstall.sh --dry-run  show what it would remove, change nothing

bindir=${CC_BIN_DIR:-$HOME/.local/bin}
label=local.ghostty-claude-restore.autosave
plist=$HOME/Library/LaunchAgents/$label.plist
claude_dir=${CLAUDE_CONFIG_DIR:-$HOME/.claude}

dry=0
case $1 in
  "") ;;
  --dry-run) dry=1 ;;
  *) echo "Usage: ./uninstall.sh [--dry-run]"; exit 1 ;;
esac

remove() {
  if (( dry )); then print -r -- "would remove: $1"; else rm -f -- "$1" && print -r -- "Removed $1"; fi
}

if launchctl print gui/$UID/$label >/dev/null 2>&1; then
  if (( dry )); then print "would stop the autosave timer ($label)"
  else launchctl bootout gui/$UID/$label && print "Stopped the autosave timer"; fi
fi
[[ -f $plist ]] && remove $plist

# Only remove commands that came from this project, never another tool's cc-save.
for c in cc-save cc-restore; do
  f=$bindir/$c
  [[ -f $f ]] || continue
  if grep -q 'ghostty-claude-restore' $f; then remove $f
  else print -r -- "Left $f alone: it is not from ghostty-claude-restore."; fi
done

print "Your saves are still in $claude_dir/ghostty-restore.tsv and $claude_dir/cc-snapshots/. Delete them by hand if you want them gone."
