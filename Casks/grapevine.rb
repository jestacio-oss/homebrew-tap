# Cask template rendered by scripts/macos-release-publish.sh into
# Casks/grapevine.rb in the shared public tap jestacio-oss/homebrew-tap
# (`brew install --cask jestacio-oss/tap/grapevine`). The DMG is a release asset
# of jestacio-oss/preview-releases tagged grapevine.photos-macos-v<version>
# (FB-436.1); the publish script refuses a template whose url differs.
cask "grapevine" do
  version "2026.12.1"
  sha256 "2eae29e7937f8b90a5a0fa672dded3f5eebd256981f3790c6a18caafb624fddf"

  url "https://github.com/jestacio-oss/preview-releases/releases/download/grapevine.photos-macos-v#{version}/Grapevine-#{version}.dmg"
  name "Grapevine"
  desc "Self-hosted family photo and video server"
  homepage "https://github.com/jestacio-oss/preview-releases"

  # Homebrew 7+ deprecates the string form `">= :ventura"` in favor of `:ventura`,
  # which evaluates to `MacOSRequirement(version >= "13")` (macOS 13.0+).
  depends_on arch: :arm64
  depends_on macos: :ventura

  app "Grapevine.app"
  # FB-440: Keep the household server running across `brew upgrade --cask grapevine`
  # (and `brew reinstall`) without user interaction, while leaving fresh installs
  # and `brew uninstall` (with or without `--zap`) stopped. Never touches user data.
  generated_script "grapevine-cask-helper.sh", content: <<~'SH'
    #!/bin/bash
    set -euo pipefail
    umask 077

    ACTION="${1:-}"
    VERSION="${2:-}"
    APP_BUNDLE="${3:-/Applications/Grapevine.app}"
    CASKROOM_DIR="${4:-}"

    UID_NUM="$(id -u)"
    BREW_PID="${PPID}"
    BASE_TMP="${TMPDIR:-/tmp}"
    BASE_TMP="${BASE_TMP%/}"
    STATE_DIR="${BASE_TMP}/photos.grapevine.cask-${UID_NUM}"
    STATE_OK=0

    if [ ! -L "${STATE_DIR}" ]; then
      if [ ! -e "${STATE_DIR}" ]; then
        mkdir -p -m 700 "${STATE_DIR}" 2>/dev/null || true
      fi
      if [ ! -L "${STATE_DIR}" ] && [ -d "${STATE_DIR}" ] && [ -O "${STATE_DIR}" ]; then
        chmod 700 "${STATE_DIR}" 2>/dev/null || true
        STATE_OK=1
        for stale in "${STATE_DIR}"/state.*; do
          [ -e "${stale}" ] || continue
          stale_pid="${stale##*.}"
          case "${stale_pid}" in
            ""|*[!0-9]*) rm -f "${stale}" 2>/dev/null || true ;;
            *)
              if ! kill -0 "${stale_pid}" 2>/dev/null; then
                rm -f "${stale}" 2>/dev/null || true
              fi
              ;;
          esac
        done
      fi
    fi

    APP_BIN="${APP_BUNDLE}/Contents/MacOS/Grapevine"
    DAEMON_BIN="${APP_BUNDLE}/Contents/Resources/grapevined"
    SERVICE_TARGET="gui/${UID_NUM}/photos.grapevine.app"

    case "${ACTION}" in
      pre-uninstall)
        WAS_SERVICE_ACTIVE=0
        if launchctl print "${SERVICE_TARGET}" >/dev/null 2>&1 ||
           pgrep -u "${UID_NUM}" -f -- "${DAEMON_BIN}" >/dev/null 2>&1; then
          WAS_SERVICE_ACTIVE=1
        fi

        WAS_APP_RUNNING=0
        if pgrep -u "${UID_NUM}" -f -- "${APP_BIN}" >/dev/null 2>&1; then
          WAS_APP_RUNNING=1
        fi

        if [ "${STATE_OK}" -eq 1 ]; then
          STATE_FILE="${STATE_DIR}/state.${BREW_PID}"
          rm -f "${STATE_FILE}" 2>/dev/null || true
          BREW_ARGS="$(ps -o args= -p "${BREW_PID}" 2>/dev/null || true)"
          IS_UNINSTALL=0
          if printf '%s\n' "${BREW_ARGS}" |
             grep -Eq '(^|[[:space:]])(uninstall|remove|rm)([[:space:]]|$)|(^|[[:space:]])--zap([[:space:]]|$)'; then
            IS_UNINSTALL=1
          fi
          if [ "${IS_UNINSTALL}" -eq 0 ] &&
             { [ "${WAS_SERVICE_ACTIVE}" -eq 1 ] || [ "${WAS_APP_RUNNING}" -eq 1 ]; }; then
            TMP_STATE="${STATE_FILE}.tmp.$$"
            rm -f "${TMP_STATE}" 2>/dev/null || true
            if [ ! -L "${TMP_STATE}" ]; then
              printf 'WAS_SERVICE_ACTIVE=%s\nWAS_APP_RUNNING=%s\n' \
                "${WAS_SERVICE_ACTIVE}" "${WAS_APP_RUNNING}" > "${TMP_STATE}"
              mv -f "${TMP_STATE}" "${STATE_FILE}"
            fi
          fi
        fi

        # 1. Stop the menu-bar app via SIGTERM (avoids Apple Event Automation prompts).
        APP_PIDS="$(pgrep -u "${UID_NUM}" -f -- "${APP_BIN}" 2>/dev/null || true)"
        if [ -n "${APP_PIDS}" ]; then
          kill -TERM ${APP_PIDS} 2>/dev/null || true
          i=0
          while [ "${i}" -lt 25 ]; do
            pgrep -u "${UID_NUM}" -f -- "${APP_BIN}" >/dev/null 2>&1 || break
            sleep 0.2
            i=$((i + 1))
          done
          STUCK_APP="$(pgrep -u "${UID_NUM}" -f -- "${APP_BIN}" 2>/dev/null || true)"
          if [ -n "${STUCK_APP}" ]; then
            kill -KILL ${STUCK_APP} 2>/dev/null || true
          fi
        fi

        # 2. Boot out LaunchAgent so KeepAlive cannot respawn grapevined mid-swap.
        if launchctl print "${SERVICE_TARGET}" >/dev/null 2>&1; then
          launchctl bootout "${SERVICE_TARGET}" >/dev/null 2>&1 ||
            launchctl remove "photos.grapevine.app" >/dev/null 2>&1 || true
        fi

        # 3. Ensure grapevined received SIGTERM and wait bounded (<=15s) to park work.
        DAEMON_PIDS="$(pgrep -u "${UID_NUM}" -f -- "${DAEMON_BIN}" 2>/dev/null || true)"
        if [ -n "${DAEMON_PIDS}" ]; then
          kill -TERM ${DAEMON_PIDS} 2>/dev/null || true
          i=0
          while [ "${i}" -lt 75 ]; do
            pgrep -u "${UID_NUM}" -f -- "${DAEMON_BIN}" >/dev/null 2>&1 || break
            sleep 0.2
            i=$((i + 1))
          done
          STUCK_DAEMON="$(pgrep -u "${UID_NUM}" -f -- "${DAEMON_BIN}" 2>/dev/null || true)"
          if [ -n "${STUCK_DAEMON}" ]; then
            kill -KILL ${STUCK_DAEMON} 2>/dev/null || true
            j=0
            while [ "${j}" -lt 10 ]; do
              pgrep -u "${UID_NUM}" -f -- "${DAEMON_BIN}" >/dev/null 2>&1 || break
              sleep 0.2
              j=$((j + 1))
            done
          fi
        fi
        ;;

      post-install)
        [ "${STATE_OK}" -eq 1 ] || exit 0
        STATE_FILE="${STATE_DIR}/state.${BREW_PID}"
        if [ ! -f "${STATE_FILE}" ] || [ -L "${STATE_FILE}" ] || [ ! -O "${STATE_FILE}" ]; then
          exit 0
        fi

        WAS_SERVICE_ACTIVE=0
        grep -qx 'WAS_SERVICE_ACTIVE=1' "${STATE_FILE}" 2>/dev/null && WAS_SERVICE_ACTIVE=1
        WAS_APP_RUNNING=0
        grep -qx 'WAS_APP_RUNNING=1' "${STATE_FILE}" 2>/dev/null && WAS_APP_RUNNING=1
        rm -f "${STATE_FILE}" 2>/dev/null || true

        if [ "${WAS_SERVICE_ACTIVE}" -ne 1 ] && [ "${WAS_APP_RUNNING}" -ne 1 ]; then
          exit 0
        fi

        # Installer runs right before Homebrew moves Grapevine.app into /Applications
        # and inherits quarantine approval. Wait bounded (<=60s) in a detached child
        # until the new bundle + receipt are finalized (or brew exits), then relaunch.
        (
          i=0
          READY=0
          INFO_PLIST="${APP_BUNDLE}/Contents/Info.plist"
          META_DIR="${CASKROOM_DIR}/.metadata/${VERSION}"
          while [ "${i}" -lt 120 ]; do
            INSTALLED_VER=""
            if [ -f "${INFO_PLIST}" ]; then
              INSTALLED_VER="$(plutil -extract CFBundleShortVersionString raw "${INFO_PLIST}" 2>/dev/null || true)"
            fi
            RECEIPT=""
            if [ -n "${CASKROOM_DIR}" ] && [ -d "${META_DIR}" ]; then
              RECEIPT="$(find "${META_DIR}" -name INSTALL_RECEIPT.json -print -quit 2>/dev/null || true)"
            fi
            if [ "${INSTALLED_VER}" = "${VERSION}" ] && [ -n "${RECEIPT}" ]; then
              READY=1
              break
            fi
            if ! kill -0 "${BREW_PID}" 2>/dev/null; then
              if [ -x "${APP_BIN}" ]; then
                READY=1
              fi
              break
            fi
            sleep 0.5
            i=$((i + 1))
          done

          if [ "${READY}" -eq 1 ] && [ -x "${APP_BIN}" ]; then
            if [ "${WAS_SERVICE_ACTIVE}" -eq 1 ]; then
              open -g "${APP_BUNDLE}" || true
            else
              open -g "${APP_BUNDLE}" --args --preserve-stopped-service || true
            fi
          fi
        ) </dev/null >/dev/null 2>&1 &
        ;;
    esac
  SH
  installer script: {
    executable: "grapevine-cask-helper.sh",
    args:       ["post-install", version.to_s, "#{appdir}/Grapevine.app", caskroom_path.to_s],
  }

  uninstall early_script: {
              executable:   "grapevine-cask-helper.sh",
              args:         ["pre-uninstall", version.to_s, "#{appdir}/Grapevine.app", caskroom_path.to_s],
              must_succeed: false,
            },
            launchctl:    "photos.grapevine.app"

  # USER DATA: These paths contain server state and logs
  # (`~/Library/Application Support/photos.grapevine.app`, including
  # `grapevined.log`), downloaded ML model weights (`Grapevine Models`), app
  # diagnostic logs, caches, and preferences. Homebrew removes them ONLY when
  # `--zap` is explicitly passed (`brew uninstall --cask --zap grapevine`),
  # never during `brew upgrade` or normal `brew uninstall`.
  #
  # NEVER list the user's photo/video library (`~/GrapevineMedia` or external
  # volumes) in `zap`, `uninstall`, or any `preflight`/`postflight` block.
  zap trash: [
    "~/Library/Application Support/Grapevine Models",
    "~/Library/Application Support/photos.grapevine.app",
    "~/Library/Caches/photos.grapevine.app",
    "~/Library/Logs/photos.grapevine.app",
    "~/Library/Preferences/photos.grapevine.app.plist",
  ]
end
