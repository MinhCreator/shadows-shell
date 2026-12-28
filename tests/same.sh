#!/usr/bin/env bash
# files that live in two of the shell's programs must be the same (they cannot import from each other)
cd "$(dirname "$0")/.." || exit 1
bad=0
for f in Scene.qml SceneBack.qml SceneAtom.qml SceneOrbit.qml SceneHorizon.qml ScenePoster.qml SceneStage.qml SceneRecap.qml SceneShapes.qml SceneSlides.qml SRoll.qml SPic.qml SGlyph.qml horizon.frag.qsb Depth.qml Fest.qml FairyLights.qml SnowCap.qml Snowfall.qml Hat.qml HudPerf.qml HudKeys.qml KeyFind.js wallfx.frag.qsb BattIcon.qml Sky.qml sky.frag sky.frag.qsb; do
  cmp -s "quickshell/rice-desktop/$f" "quickshell/rice-settings/$f" || { echo "not the same in rice-desktop and rice-settings: $f"; bad=1; }
done
# V9.8.0: the scenes stand in the SDDM theme too
for f in Scene.qml SceneBack.qml SceneAtom.qml SceneOrbit.qml SceneHorizon.qml ScenePoster.qml SRoll.qml SPic.qml horizon.frag.qsb; do
  cmp -s "quickshell/rice-desktop/$f" "sddm/darkshadow-shell/$f" || { echo "not the same in rice-desktop and the SDDM theme: $f"; bad=1; }
done
# the installer takes away files of older versions: a new file must not have one of those names (it would be gone right after installing)
clean="$(sed -n '/^reimagined_cleanup()/,/^}/p; /^remove_old_parts()/,/^}/p' install.sh | tr '\n' ' ' | sed 's/\\ */ /g')"
while read -r loop; do
  names="$(sed 's/^for x in \(.*\); do.*/\1/' <<<"$loop")"
  for x in $names; do
    case "$loop" in
      *'$BIN/$x'*) f="bin/$x" ;;
      *'rice-settings/${x}Page.qml'*) f="quickshell/rice-settings/${x}Page.qml" ;;
      *'rice-settings/$x.qml'*) f="quickshell/rice-settings/$x.qml" ;;
      *'rice-desktop/$x.qml'*) f="quickshell/rice-desktop/$x.qml" ;;
      *'rice-lockscreen/$x.qml'*) f="quickshell/rice-lockscreen/$x.qml" ;;
      *) continue ;;
    esac
    [ -e "$f" ] && { echo "not the same: the installer removes $f"; bad=1; }
  done
done < <(grep -o 'for x in [^;]*; do *rm [^;]*;' <<<"$clean")
[ "$bad" = 0 ] && echo "ok - the shared files are the same"
exit $bad
