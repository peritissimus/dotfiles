#!/usr/bin/env bash
# tmux status: free disk space on the data volume + RAM used % + 1-min load average.
# Colors shift green -> yellow -> red as disk fills / RAM fills / load approaches core count.

vol=/System/Volumes/Data
[ -d "$vol" ] || vol=/
read -r _ _ _ avail pct _ < <(df -h "$vol" | tail -1)
pct=${pct%\%}
if   [ "$pct" -ge 90 ]; then dcol=red
elif [ "$pct" -ge 80 ]; then dcol=yellow
else                         dcol=green
fi

load=$(sysctl -n vm.loadavg 2>/dev/null | awk '{print $2}')
ncpu=$(sysctl -n hw.ncpu 2>/dev/null || echo 1)
lcol=$(awk -v l="$load" -v n="$ncpu" 'BEGIN{ r=l/n; print (r>=1 ? "red" : r>=0.7 ? "yellow" : "cyan") }')

# RAM used %, matching Activity Monitor's "Memory Used" (app + wired + compressed).
mem=$(vm_stat | awk -v total="$(sysctl -n hw.memsize)" '
  /page size of/          { ps = $8 }
  /Anonymous pages/       { anon = $3 }
  /Pages purgeable/       { purg = $3 }
  /Pages wired down/      { wired = $4 }
  /occupied by compressor/{ comp = $5 }
  END { printf "%d", (anon - purg + wired + comp) * ps * 100 / total }')
if   [ "$mem" -ge 90 ]; then mcol=red
elif [ "$mem" -ge 75 ]; then mcol=yellow
else                         mcol=green
fi

printf "#[fg=%s]%s free #[fg=#4c566a]│ #[fg=%s]RAM %s%% #[fg=#4c566a]│ #[fg=%s]%s" "$dcol" "$avail" "$mcol" "$mem" "$lcol" "$load"
