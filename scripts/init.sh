#!/bin/sh
set -eu
[ ! -e .env ] || exit 0
umask 077
tmp=$(mktemp .env.XXXXXX)
trap 'rm -f "$tmp"' EXIT
while IFS= read -r line; do
  case "$line" in
    *=GENERATE) key=$(openssl rand -hex 16); echo "${line%=*}=$key" ;;
    *) echo "$line" ;;
  esac
done < .env.example > "$tmp"
ln "$tmp" .env
