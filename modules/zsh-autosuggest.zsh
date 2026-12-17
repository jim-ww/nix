_zsh_autosuggest_paths_exist() {
  local -a cw
  local w i
  cw=(${(z)1})
  for (( i = i0; i <= $#cw; i++ )); do
    w=${(Q)cw[i]}
    [[ $w == -* || $w == *(://|[[:space:]\$\`*?\[])* ]] && continue
    [[ $w == */* || $w == ?*.[[:alnum:]]## ]] || continue
    [[ -e ${w/#\~/$HOME} ]] || return 1
  done
}

_zsh_autosuggest_strategy_history_existing() {
  emulate -L zsh
  setopt EXTENDED_GLOB
  local pat="${1//(#m)[\\*?[\]<>()|^~#]/\\$MATCH}*"
  local cand=${history[(r)$pat]}
  [[ -n $cand ]] || return
  local -a pw
  local -A seen
  local k i0 rest
  pw=(${(z)1})
  i0=$#pw
  if [[ $1 == *[[:space:]] ]]; then
    (( i0++ ))
    rest=${cand[$#1,-1]}
  else
    rest=${cand[$#1-$#pw[-1]+1,-1]}
  fi
  (( i0 < 2 )) && i0=2
  if [[ $rest != *[/.]* ]] || _zsh_autosuggest_paths_exist $cand; then
    typeset -g suggestion=$cand
    return
  fi
  seen[$cand]=1
  for k in ${${(On)${(k)history[(R)$pat]}}[2,20]}; do
    cand=$history[$k]
    (( $+seen[$cand] )) && continue
    seen[$cand]=1
    if _zsh_autosuggest_paths_exist $cand; then
      typeset -g suggestion=$cand
      return
    fi
  done
}
