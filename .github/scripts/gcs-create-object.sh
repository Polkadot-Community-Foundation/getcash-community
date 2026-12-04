#!/usr/bin/env bash
#
# Upload a file to a Cloud Storage bucket as a new object, through the JSON API's insert with
# ifGenerationMatch=0: it is refused if the name is taken, so nothing is ever replaced, and it needs
# no read or list access, which `gcloud storage cp` uses before an upload.
#
# Usage: gcs-create-object.sh BUCKET OBJECT FILE
#   BUCKET  the bucket's name
#   OBJECT  the new object's name: letters, digits and ._-/ only, no leading slash, no ..
#   FILE    the file to upload
# Environment: CLOUDSDK_AUTH_CREDENTIAL_FILE_OVERRIDE, the caller's credentials file, from which
#   gcloud mints a short-lived access token. The token is masked in the log and never printed.
# Output: the created object's name and size on stdout. On failure, only the HTTP status and Cloud
#   Storage's error code and reason, never its error message or gcloud's: this log is public. A 412
#   (the name is taken) prints the file's sha256, to compare with the object an earlier attempt may
#   have stored.
# Exit: 0 created and read back from the response; 64 usage; 1 the token, the upload or the check
#   of the response failed.
# Example: gcs-create-object.sh "$BUCKET" staging/getcash/123-1/app.car ./handoff/app.car

set -euo pipefail
export LC_ALL=C

fail() { echo "::error::$*" >&2; exit 1; }

[ "$#" -eq 3 ] || { echo "usage: $0 BUCKET OBJECT FILE" >&2; exit 64; }
bucket="$1" object="$2" file="$3"
[[ "$bucket" =~ ^[a-z0-9][a-z0-9._-]{1,220}[a-z0-9]$ ]] || fail "not a bucket name"
[[ "$object" =~ ^[A-Za-z0-9._-][A-Za-z0-9._/-]*$ ]] && [[ "$object" != *..* ]] && [[ "$object" != */ ]] \
  || fail "not an object name this uploads: $object"
[ -f "$file" ] || fail "no file at $file"
[ -n "${CLOUDSDK_AUTH_CREDENTIAL_FILE_OVERRIDE:-}" ] && [ -f "$CLOUDSDK_AUTH_CREDENTIAL_FILE_OVERRIDE" ] \
  || fail "CLOUDSDK_AUTH_CREDENTIAL_FILE_OVERRIDE does not name a credentials file"
command -v gcloud > /dev/null || fail "gcloud is not on the runner"

token="$(gcloud auth print-access-token --quiet 2> /dev/null)" || fail "no access token from the credentials file"
[ -n "$token" ] || fail "no access token from the credentials file"
echo "::add-mask::$token"

size="$(stat -c %s -- "$file")"
url="https://storage.googleapis.com/upload/storage/v1/b/${bucket}/o?uploadType=media&ifGenerationMatch=0&name=${object//\//%2F}"
body="$(mktemp)"
trap 'rm -f -- "$body"' EXIT
# The token reaches curl through a file descriptor, not its command line. -T streams the file
# (reopened on each attempt); -X POST is the JSON API's insert. Every failure is retried: each
# attempt only creates, so should an attempt whose answer was lost have stored the object, the
# next is refused (412) and nothing is replaced. The response goes to a file, which each attempt
# overwrites; a transfer that stalls for a minute counts as failed.
status=0
http="$(curl --silent --show-error --fail-with-body --proto '=https' --tlsv1.2 \
  --retry 3 --retry-delay 5 --retry-all-errors --connect-timeout 30 --speed-limit 1024 --speed-time 60 \
  -X POST -H @<(printf 'Authorization: Bearer %s\n' "$token") \
  -H 'Content-Type: application/octet-stream' -T "$file" \
  --output "$body" --write-out '%{http_code}' "$url")" || status=$?
unset token
if [ "$status" -ne 0 ]; then
  if [ "${http:-}" = 412 ]; then
    fail "$object exists already (HTTP 412): an earlier attempt may have stored it; its sha256 should be $(sha256sum < "$file" | cut -d' ' -f1)"
  fi
  reason="$(jq -r '[.error.code // empty, .error.status // empty, (.error.errors[0].reason // empty)] | map(tostring) | join(" ")' "$body" 2> /dev/null || true)"
  fail "the upload of $object failed (curl exit $status, last HTTP status ${http:-none}${reason:+; $reason})"
fi

jq -e --arg name "$object" --arg size "$size" '.name == $name and .size == $size' "$body" > /dev/null 2>&1 \
  || fail "the upload's response does not describe $object with $size bytes"
echo "$object $size"
