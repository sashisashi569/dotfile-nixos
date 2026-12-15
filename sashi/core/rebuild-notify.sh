# The configured paths below are substituted by rebuild-notify.nix before
# this script is written into the Nix store.
STATE_DIR=@STATE_DIR@
REPO_URL=@REPO_URL@
REPO_PATH=@REPO_PATH@

PROFILES_DIR=/nix/var/nix/profiles
PROFILE_LINK="$PROFILES_DIR/system"
CURRENT_SYSTEM=/run/current-system

export GIT_TERMINAL_PROMPT=0

revision_of() {
  local root="$1"
  if [ -n "$root" ] && [ -x "$root/sw/bin/nixos-version" ]; then
    "$root/sw/bin/nixos-version" --configuration-revision 2>/dev/null || true
  fi
}

find_previous_generation() {
  local current_id="$1"
  local best_id=-1
  local best_target=""
  local link base id target
  for link in "$PROFILES_DIR"/system-*-link; do
    [ -L "$link" ] || continue
    base=$(basename "$link")
    id=${base#system-}
    id=${id%-link}
    case "$id" in
      ''|*[!0-9]*) continue ;;
    esac
    if [ "$id" -lt "$current_id" ] && [ "$id" -gt "$best_id" ]; then
      target=$(readlink -f "$link" 2>/dev/null || true)
      if [ -n "$target" ]; then
        best_id="$id"
        best_target="$target"
      fi
    fi
  done
  printf '%s\n' "$best_target"
}

REPO_ARGS=()
choose_repository() {
  local need_new="$1"
  local need_old="$2"
  local has_local=0
  if [ -e "$REPO_PATH/.git" ]; then
    has_local=1
  fi

  if [ "$has_local" = 1 ] &&
    git -C "$REPO_PATH" cat-file -e "${need_new}^{commit}" 2>/dev/null; then
    if [ -z "$need_old" ] || [ "$need_old" = "$need_new" ] ||
      git -C "$REPO_PATH" cat-file -e "${need_old}^{commit}" 2>/dev/null; then
      REPO_ARGS=(-C "$REPO_PATH")
      return 0
    fi
  fi

  # Fall back to a root-free bare cache when the local checkout does not know
  # the commit (for example a generation built by the weekly remote upgrade).
  local cache_dir="$STATE_DIR/repo.git"
  mkdir -p "$STATE_DIR"
  if [ ! -d "$cache_dir" ]; then
    git clone --bare --quiet "$REPO_URL" "$cache_dir" >/dev/null 2>&1 || true
  else
    git --git-dir="$cache_dir" fetch --quiet --prune origin \
      '+refs/heads/*:refs/heads/*' >/dev/null 2>&1 ||
      git --git-dir="$cache_dir" fetch --quiet --prune origin >/dev/null 2>&1 || true
  fi

  if [ -d "$cache_dir" ] &&
    git --git-dir="$cache_dir" cat-file -e "${need_new}^{commit}" 2>/dev/null; then
    REPO_ARGS=(--git-dir="$cache_dir")
    return 0
  fi

  if [ "$has_local" = 1 ] &&
    git -C "$REPO_PATH" cat-file -e "${need_new}^{commit}" 2>/dev/null; then
    REPO_ARGS=(-C "$REPO_PATH")
    return 0
  fi

  return 1
}

watch_generation() {
  umask 022
  local logs_dir="$STATE_DIR/logs"
  mkdir -p "$logs_dir"

  local link_name new_target
  link_name=$(readlink "$PROFILE_LINK" 2>/dev/null || true)
  link_name=$(basename "$link_name")
  new_target=$(readlink -f "$PROFILE_LINK" 2>/dev/null || true)
  if [ -z "$new_target" ]; then
    echo "nixos-rebuild-notify: no system profile" >&2
    return 0
  fi

  local state_file="$STATE_DIR/last-generation"
  if [ ! -s "$state_file" ]; then
    # First run after installing this feature: remember the current
    # generation without announcing the deployment itself.
    printf '%s\n' "$link_name" > "$state_file"
    return 0
  fi
  local last
  last=$(cat "$state_file" 2>/dev/null || true)
  if [ "$last" = "$link_name" ]; then
    return 0
  fi
  # Record before doing any slow work so duplicate path events do not notify
  # twice for the same generation.
  printf '%s\n' "$link_name" > "$state_file"

  local gen instance
  case "$link_name" in
    system-*-link)
      gen=${link_name#system-}
      gen=${gen%-link}
      ;;
    *)
      gen=unknown
      ;;
  esac
  case "$gen" in
    ''|*[!0-9]*) instance=$(date +%s) ;;
    *) instance="$gen" ;;
  esac

  local current_before
  current_before=$(readlink -f "$CURRENT_SYSTEM" 2>/dev/null || true)

  # nixos-rebuild updates the profile before running switch-to-configuration
  # in a transient unit.  Wait for that unit so switch can be told apart from
  # boot and so the commit log reflects the finished switch.
  sleep 1
  local waited=0 switch_state
  while [ "$waited" -lt 300 ]; do
    switch_state=$(systemctl is-active nixos-rebuild-switch-to-configuration.service 2>/dev/null || true)
    case "$switch_state" in
      active|activating|reloading|deactivating)
        sleep 1
        waited=$((waited + 1))
        ;;
      *)
        break
        ;;
    esac
  done

  local current_after mode mode_ja
  current_after=$(readlink -f "$CURRENT_SYSTEM" 2>/dev/null || true)
  if [ "$current_after" = "$new_target" ]; then
    mode=applied
    mode_ja="適用"
  else
    mode=added
    mode_ja="追加（次回起動時に適用）"
  fi

  local old_target=""
  if [ "$mode" = applied ]; then
    if [ -n "$current_before" ] && [ "$current_before" != "$new_target" ]; then
      old_target="$current_before"
    fi
    if [ -z "$old_target" ] && [ "$gen" != unknown ]; then
      old_target=$(find_previous_generation "$gen")
    fi
    if [ -z "$old_target" ]; then
      old_target="$current_before"
    fi
  else
    if [ "$gen" != unknown ]; then
      old_target=$(find_previous_generation "$gen")
    fi
    if [ -z "$old_target" ]; then
      old_target="$current_before"
    fi
  fi

  local new_raw old_raw new_rev old_rev new_dirty=0 old_dirty=0
  new_raw=$(revision_of "$new_target")
  old_raw=""
  if [ -n "$old_target" ]; then
    old_raw=$(revision_of "$old_target")
  fi
  new_rev="$new_raw"
  case "$new_rev" in
    *-dirty)
      new_dirty=1
      new_rev=${new_rev%-dirty}
      ;;
  esac
  old_rev="$old_raw"
  case "$old_rev" in
    *-dirty)
      old_dirty=1
      old_rev=${old_rev%-dirty}
      ;;
  esac

  local have_git=0
  local subject=""
  local old_available=0
  local range_commits=0
  if [ -n "$new_rev" ] && choose_repository "$new_rev" "$old_rev"; then
    have_git=1
    subject=$(git "${REPO_ARGS[@]}" log -1 --format=%s "$new_rev" 2>/dev/null || true)
    if [ -n "$old_rev" ] &&
      git "${REPO_ARGS[@]}" cat-file -e "${old_rev}^{commit}" 2>/dev/null; then
      old_available=1
      if [ "$old_rev" != "$new_rev" ] &&
        git "${REPO_ARGS[@]}" merge-base --is-ancestor "$old_rev" "$new_rev" 2>/dev/null; then
        range_commits=$(git "${REPO_ARGS[@]}" rev-list --count "$old_rev..$new_rev" 2>/dev/null || echo 0)
      fi
    fi
  fi

  local base="$logs_dir/$instance"
  local log_file="$base.txt"
  local summary_file="$base.summary"
  local body_file="$base.body"

  local short=unknown
  if [ -n "$new_rev" ]; then
    short=${new_rev:0:8}
  fi

  local summary body
  if [ "$mode" = applied ]; then
    summary="NixOS 世代 $gen を適用しました"
  else
    summary="NixOS 世代 $gen を追加しました（次回起動時に適用）"
  fi
  if [ "$new_dirty" = 1 ]; then
    summary="$summary（未コミットの変更あり）"
  fi
  if [ -n "$subject" ]; then
    body="$short $subject"
    if [ "$range_commits" -gt 1 ] 2>/dev/null; then
      body="$body（$range_commits コミット）"
    fi
  elif [ -n "$new_rev" ]; then
    body="commit $short"
  else
    body="コミット情報を取得できませんでした"
  fi
  printf '%s\n' "$summary" > "$summary_file"
  printf '%s\n' "$body" > "$body_file"

  local tmp="$log_file.tmp"
  {
    printf 'NixOS 世代 %s: %s\n' "$gen" "$mode_ja"
    printf '新しいシステム: %s\n' "$new_target"
    if [ -n "$new_rev" ]; then
      printf '新しいコミット: %s%s\n' "$new_rev" "$( [ "$new_dirty" = 1 ] && printf ' (dirty)' || true )"
    else
      printf '新しいコミット: 不明（configurationRevision 未設定）\n'
    fi
    if [ -n "$old_rev" ]; then
      printf '前のコミット: %s%s\n' "$old_rev" "$( [ "$old_dirty" = 1 ] && printf ' (dirty)' || true )"
    else
      printf '前のコミット: 不明\n'
    fi
    printf '生成日時: %s\n' "$(date '+%Y-%m-%d %H:%M:%S %Z')"
    printf '\n'
    if [ "$have_git" = 1 ]; then
      if [ "$old_available" = 1 ] && [ "$old_rev" != "$new_rev" ] &&
        [ "$range_commits" -gt 0 ] 2>/dev/null; then
        printf '=== %s..%s (%s コミット) ===\n\n' "$old_rev" "$new_rev" "$range_commits"
        git "${REPO_ARGS[@]}" log --format=fuller "$old_rev..$new_rev" ||
          printf 'コミットログの取得に失敗しました。\n'
      elif [ -n "$old_rev" ] && [ "$old_rev" = "$new_rev" ]; then
        printf '=== 前の世代と同じコミットです（再ビルド） ===\n\n'
        git "${REPO_ARGS[@]}" log -1 --format=fuller "$new_rev" ||
          printf 'コミットログの取得に失敗しました。\n'
      else
        printf '=== 新しい世代のコミット ===\n\n'
        git "${REPO_ARGS[@]}" log -1 --format=fuller "$new_rev" ||
          printf 'コミットログの取得に失敗しました。\n'
      fi
    else
      printf 'コミットメッセージを取得できませんでした。\n'
      printf 'リポジトリ %s から commit %s を取得できませんでした。\n' "$REPO_PATH" "${new_rev:-unknown}"
    fi
  } > "$tmp"
  mv "$tmp" "$log_file"

  systemctl --user start --no-block "nixos-rebuild-notify-dialog@$instance.service"
}

show_dialog() {
  local instance="$1"
  local base="$STATE_DIR/logs/$instance"
  local log_file="$base.txt"
  local summary_file="$base.summary"
  local body_file="$base.body"
  local summary body
  summary=$(cat "$summary_file" 2>/dev/null || true)
  body=$(cat "$body_file" 2>/dev/null || true)
  if [ -z "$summary" ]; then
    summary="NixOS 世代 $instance が更新されました"
  fi
  if [ ! -r "$log_file" ]; then
    printf 'コミットログが見つかりません: %s\n' "$log_file" > "$log_file" 2>/dev/null || true
  fi

  local action=""
  local attempts=0
  while [ "$attempts" -lt 5 ]; do
    attempts=$((attempts + 1))
    if action=$(notify-send \
      --app-name="NixOS" \
      --icon=system-software-update \
      --urgency=normal \
      --expire-time=0 \
      --action="default=コミットを表示" \
      --wait \
      "$summary" "$body" 2>/dev/null); then
      break
    fi
    action=""
    sleep 1
  done

  case "$action" in
    default)
      exec kitty --title "NixOS リビルドのコミット (世代 $instance)" less "$log_file"
      ;;
  esac
}

case "${1:-}" in
  watch)
    watch_generation
    ;;
  dialog)
    show_dialog "${2:?missing generation}"
    ;;
  *)
    echo "usage: $0 {watch|dialog <generation>}" >&2
    exit 2
    ;;
esac
