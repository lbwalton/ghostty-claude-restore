#!/bin/zsh
# Install ghostty-claude-restore: copies cc-save and cc-restore into ~/.local/bin
# and starts the autosave timer (a launchd agent that runs cc-save every 5 min).
#
#   ./install.sh                 install the commands and turn on autosave
#   ./install.sh --no-autosave   install the commands only (save by hand with cc-save)
#   ./install.sh --dry-run       show what it would do, change nothing
#
# Running it again is safe: it replaces the commands and restarts the timer.
# Set CC_BIN_DIR to install the commands somewhere other than ~/.local/bin.

repo=${0:A:h}
bindir=${CC_BIN_DIR:-$HOME/.local/bin}
label=local.ghostty-claude-restore.autosave
plist=$HOME/Library/LaunchAgents/$label.plist
log=$HOME/Library/Logs/ghostty-claude-restore.log
every=300   # seconds between autosaves

dry=0; autosave=1
for a in "$@"; do
  case $a in
    --dry-run)     dry=1 ;;
    --no-autosave) autosave=0 ;;
    *) echo "Usage: ./install.sh [--no-autosave] [--dry-run]"; exit 1 ;;
  esac
done

die()  { print -r -- "Stopped: $*" >&2; exit 1 }
warn() { print -r -- "Note: $*" }
run()  { if (( dry )); then print -r -- "would run: $*"; else "$@" || die "$1 failed"; fi }

# ---- Checks ----
[[ $(uname) == Darwin ]] || die "this works on macOS only (it drives Ghostty with AppleScript)."
command -v jq >/dev/null || die "it needs jq. It ships with macOS 15 and newer; otherwise: brew install jq"

app=""
for d in /Applications ~/Applications; do [[ -d $d/Ghostty.app ]] && { app=$d/Ghostty.app; break }; done
if [[ -z $app ]]; then
  warn "Ghostty.app was not found in /Applications or ~/Applications. Restore needs Ghostty 1.3 or newer."
else
  ver=$(plutil -extract CFBundleShortVersionString raw $app/Contents/Info.plist 2>/dev/null)
  major=${ver%%.*}; rest=${ver#*.}; minor=${rest%%.*}
  if [[ $major == <-> && $minor == <-> ]] && (( major < 1 || (major == 1 && minor < 3) )); then
    die "Ghostty $ver is too old. Restore needs 1.3 or newer (AppleScript arrived in 1.3)."
  fi
fi
command -v claude >/dev/null || warn "the claude command was not found on your PATH. Restore types 'claude --resume' into each tab."

# ---- Commands ----
run mkdir -p $bindir
run install -m 755 $repo/bin/cc-save $repo/bin/cc-restore $bindir/
(( dry )) || print "Installed cc-save and cc-restore in $bindir"

# ---- Autosave timer ----
if (( autosave )); then
  envxml="<key>PATH</key><string>/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin:/usr/local/bin</string>"
  [[ -n $CLAUDE_CONFIG_DIR ]] && envxml+="
    <key>CLAUDE_CONFIG_DIR</key><string>$CLAUDE_CONFIG_DIR</string>"
  xml="<?xml version=\"1.0\" encoding=\"UTF-8\"?>
<!DOCTYPE plist PUBLIC \"-//Apple//DTD PLIST 1.0//EN\" \"http://www.apple.com/DTDs/PropertyList-1.0.dtd\">
<plist version=\"1.0\">
<dict>
  <key>Label</key><string>$label</string>
  <key>ProgramArguments</key>
  <array><string>/bin/zsh</string><string>$bindir/cc-save</string><string>--auto</string></array>
  <key>EnvironmentVariables</key>
  <dict>
    $envxml
  </dict>
  <key>StartInterval</key><integer>$every</integer>
  <key>RunAtLoad</key><true/>
  <key>LowPriorityIO</key><true/>
  <key>ProcessType</key><string>Background</string>
  <key>StandardErrorPath</key><string>$log</string>
</dict>
</plist>"
  if (( dry )); then
    print "would write $plist:"
    print -r -- $xml | sed 's/^/    /'
  else
    mkdir -p ${plist:h} ${log:h}
    print -r -- $xml > $plist
    plutil -lint -s $plist || die "the timer file did not pass plutil -lint: $plist"
  fi
  # Restart the timer if it was already running (a re-install).
  if launchctl print gui/$UID/$label >/dev/null 2>&1; then
    run launchctl bootout gui/$UID/$label
    if (( ! dry )); then
      for i in {1..10}; do launchctl print gui/$UID/$label >/dev/null 2>&1 || break; sleep 0.5; done
    fi
  fi
  run launchctl bootstrap gui/$UID $plist
  (( dry )) || print "Autosave is on: cc-save runs every $(( every / 60 )) min while Ghostty is open."
fi

(( dry )) && { print "Dry run: nothing was changed."; exit 0 }

print
[[ :$PATH: == *:$bindir:* ]] || warn "$bindir is not on your PATH. Add this to ~/.zshrc, then open a new tab:
      export PATH=\"$bindir:\$PATH\""
print "Next:
  cc-save            save now (macOS may ask once to let your terminal control Ghostty: allow it)
  cc-save --status   check autosave and the last save
  cc-restore         after a restart, reopen every session"
