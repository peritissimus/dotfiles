#!/bin/sh
# Git segment for the active tmux pane.
CDPATH='' cd -P -- "${1:-.}" 2>/dev/null || exit 0

# Find the worktree without starting Git on every tick outside a repository.
root=$PWD
while [ ! -e "$root/.git" ]; do
  [ -n "$root" ] || exit 0
  root=${root%/*}
done

# Linked worktrees and submodules can point to an absolute or relative gitdir.
gitdir=$root/.git
if [ -f "$gitdir" ]; then
  IFS= read -r link < "$gitdir"
  gitdir=${link#gitdir: }
  case $gitdir in
    /*) ;;
    *) gitdir=$root/$gitdir ;;
  esac
fi

state=
if   [ -d "$gitdir/rebase-merge" ];          then state=rebase
elif [ -f "$gitdir/rebase-apply/rebasing" ]; then state=rebase
elif [ -f "$gitdir/rebase-apply/applying" ]; then state=am
elif [ -d "$gitdir/rebase-apply" ];          then state=am-rebase
elif [ -f "$gitdir/MERGE_HEAD" ];            then state=merge
elif [ -f "$gitdir/CHERRY_PICK_HEAD" ];      then state=cherry-pick
elif [ -f "$gitdir/REVERT_HEAD" ];           then state=revert
elif [ -f "$gitdir/BISECT_LOG" ];            then state=bisect
fi

# Collect all counts in one pass, without writing the index in the background.
git --no-optional-locks status --porcelain=v2 --branch --show-stash \
  --ahead-behind --untracked-files=normal 2>/dev/null |
awk -v state="$state" '
  /^# branch\.oid /  { oid = $3 }
  /^# branch\.head / { branch = $3 }
  /^# branch\.ab /   { ahead = $3 + 0; behind = -$4 }
  /^# stash /        { stash = $3 }

  # Ordinary and renamed paths have independent index and worktree columns.
  /^[12] / {
    if (substr($2, 1, 1) != ".") staged++
    if (substr($2, 2, 1) != ".") modified++
  }
  /^u /  { conflict++ }
  /^\? / { untracked++ }

  END {
    if (branch == "") exit
    if (branch == "(detached)") branch = ":" substr(oid, 1, 7)
    gsub(/#/, "##", branch)  # tmux expands format codes in job output.

    if (state) printf "#[fg=red,bold][%s] ", state
    printf "#[fg=green,bold]"
    if (oid == "(initial)") printf "%s [no commits yet]", branch
    else printf "%s%s", (state ? "" : " "), branch

    if (ahead || behind) printf " #[fg=default,nobold]"
    if (behind) printf "↓%d", behind
    if (ahead) printf "↑%d", ahead
    if (staged)    printf " #[fg=green,nobold]● %d", staged
    if (conflict)  printf " #[fg=red,nobold]✖ %d", conflict
    if (modified)  printf " #[fg=cyan,bold]✚ %d", modified
    if (stash)     printf " #[fg=cyan,nobold]⚑ %d", stash
    if (untracked) printf " #[fg=green,bold]… %d", untracked
    if (!staged && !conflict && !modified && !untracked && oid != "(initial)")
      printf " #[fg=green,nobold]✔"
    print "#[default]"
  }
'
