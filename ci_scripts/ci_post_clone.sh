#!/usr/bin/env bash
# Xcode Cloud: writes the git-ignored Config/Secrets.xcconfig from the
# workflow's secret environment variables, which Config/OpenCast.xcconfig
# includes. A missing variable leaves that setting blank (no ad detection
# without a listener key, or notifications kept on device), as in a checkout
# without secrets.
set -euo pipefail

secrets="${CI_PRIMARY_REPOSITORY_PATH}/Config/Secrets.xcconfig"

{
  echo "// Written by ci_scripts/ci_post_clone.sh."
  if [[ -n "${AD_ANALYSIS_WORKER:-}" ]]; then
    # xcconfig treats "//" as a comment, so the host goes in without a scheme.
    echo "AD_ANALYSIS_WORKER = ${AD_ANALYSIS_WORKER#https://}"
  else
    echo "warning: AD_ANALYSIS_WORKER is not set; ad detection needs a listener key" >&2
  fi
  if [[ -n "${NOTIFICATIONS_WORKER:-}" ]]; then
    # xcconfig treats "//" as a comment, so the host goes in without a scheme.
    echo "NOTIFICATIONS_WORKER = ${NOTIFICATIONS_WORKER#https://}"
  else
    echo "warning: NOTIFICATIONS_WORKER is not set; notifications stay on device" >&2
  fi
} > "${secrets}"

echo "Wrote ${secrets}"
