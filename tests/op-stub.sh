#!/usr/bin/env bash
# No network: forward op run; with `stub-ok`, list/get a fake item or log a read.
subcommand=${1:-}
if [[ ${OP_SERVICE_ACCOUNT_TOKEN:-} == stub-ok && $subcommand == read ]]; then
  printf '%s\n' "${2:-}" >> "$HOME/op-read.log"
  if [[ ${2:-} == 'op://claude-dev/example-openssh/private key?ssh-format=openssh' ]]; then
    # ssh-add is stubbed with false, so it may close the pipe before this write.
    trap '' PIPE
    printf '%s\n' 'non-secret key placeholder' || :
    exit 0
  fi
  exit 1
fi
if [[ ${OP_SERVICE_ACCOUNT_TOKEN:-} == stub-ok* && $subcommand == item ]]; then
  case ${2:-} in
    list) printf '%s %s\n' "$OP_SERVICE_ACCOUNT_TOKEN" "${4:-}" >> "$HOME/op-list.log"   # $4: the --vault name
          echo '[{"id":"item1"}]'; exit 0 ;;
    get) cat >/dev/null
         echo '{"id":"item1","title":"Example Item","fields":[{"label":"credential","value":"s3cret-value"},{"label":"note","value":""}]}'
         exit 0 ;;
  esac
fi
if [[ $subcommand == run ]]; then
  printf '%s\n' "${OP_SERVICE_ACCOUNT_TOKEN:-}" > "$HOME/op-run.log"
  shift
  while (( $# )); do
    if [[ $1 == -- && $# -gt 1 ]]; then
      shift
      exec "$@"
    fi
    shift
  done
fi
echo "op-stub: $subcommand not supported" >&2
exit 1
