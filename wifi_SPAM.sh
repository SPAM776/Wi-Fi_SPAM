#!/data/data/com.termux/files/usr/bin/bash

# ============================================================
#                    WIFI RECON
#              Termux Wi-Fi Scanner
# ============================================================

# ---------- Colors ----------
CYAN='\033[1;36m'
BLUE='\033[1;34m'
GREEN='\033[1;32m'
YELLOW='\033[1;33m'
RED='\033[1;31m'
WHITE='\033[1;37m'
GRAY='\033[0;37m'
RESET='\033[0m'

# ---------- Check dependencies ----------
command -v jq >/dev/null 2>&1 || {
    echo -e "${RED}[!] jq is not installed.${RESET}"
    echo "Install it with: pkg install jq"
    exit 1
}

command -v termux-wifi-scaninfo >/dev/null 2>&1 || {
    echo -e "${RED}[!] termux-wifi-scaninfo not found.${RESET}"
    echo "Install Termux:API and run: pkg install termux-api"
    exit 1
}

# ---------- Draw header ----------
header() {
    clear

    echo -e "${CYAN}"
    echo "╔══════════════════════════════════════════════╗"
    echo "║                  WI-FI SPAM                  ║"
    echo "╚══════════════════════════════════════════════╝"
    echo -e "${RESET}"
}

# ---------- Get Wi-Fi scan ----------
get_scan() {
    termux-wifi-scaninfo 2>/dev/null
}

# ---------- Security detection ----------
get_security() {
    local caps="$1"

    if echo "$caps" | grep -qi "WPA3"; then
        echo "WPA3-PSK"
    elif echo "$caps" | grep -qi "WPA2"; then
        echo "WPA2-PSK"
    elif echo "$caps" | grep -qi "WPA"; then
        echo "WPA-PSK"
    elif echo "$caps" | grep -qi "WEP"; then
        echo "WEP"
    elif [ -z "$caps" ]; then
        echo "OPEN"
    else
        echo "$caps"
    fi
}

# ---------- Main ----------
while true; do

    header

    echo -e "${CYAN}[*] Scanning nearby Wi-Fi networks...${RESET}"
    echo

    SCAN=$(get_scan)

    if [ -z "$SCAN" ] || [ "$SCAN" = "[]" ]; then
        echo -e "${RED}[!] No Wi-Fi scan results.${RESET}"
        echo
        echo -e "${YELLOW}Check:${RESET}"
        echo "  1. Wi-Fi is enabled"
        echo "  2. Location is enabled"
        echo "  3. Termux:API is installed"
        echo "  4. Termux:API has location permission"
        echo
        read -p "Press Enter to retry..."
        continue
    fi

    COUNT=$(echo "$SCAN" | jq 'length')

    if [ "$COUNT" -eq 0 ]; then
        echo -e "${RED}[!] No networks found.${RESET}"
        read -p "Press Enter to retry..."
        continue
    fi

    # ---------- Network list ----------
    for ((i=0; i<COUNT; i++)); do

        SSID=$(echo "$SCAN" | jq -r ".[$i].ssid // \"<Hidden>\"")
        RSSI=$(echo "$SCAN" | jq -r ".[$i].rssi // \"?\"")
        FREQ=$(echo "$SCAN" | jq -r ".[$i].frequency_mhz // \"?\"")

        # Limit long SSIDs for clean terminal output
        if [ "${#SSID}" -gt 27 ]; then
            SSID="${SSID:0:24}..."
        fi

        printf "${YELLOW}[%02d]${RESET} %-28s | %4s dBm | %4s MHz\n" \
            "$((i+1))" \
            "$SSID" \
            "$RSSI" \
            "$FREQ"
    done

    echo
    echo -e "${GRAY}──────────────────────────────────────────────${RESET}"
    read -r -p $'\n~ $ Select network: ' SELECTED
    # ---------- Exit ----------
    if [[ "$SELECTED" == "q" || "$SELECTED" == "Q" ]]; then
        clear
        exit 0
    fi

    # ---------- Validate selection ----------
    if ! [[ "$SELECTED" =~ ^[0-9]+$ ]]; then
        echo -e "${RED}[!] Enter a network number.${RESET}"
        sleep 1
        continue
    fi

    if [ "$SELECTED" -lt 1 ] || [ "$SELECTED" -gt "$COUNT" ]; then
        echo -e "${RED}[!] Invalid network number.${RESET}"
        sleep 1
        continue
    fi

    INDEX=$((SELECTED - 1))

    # ---------- Selected network ----------
    SSID=$(echo "$SCAN" | jq -r ".[$INDEX].ssid // \"<Hidden>\"")
    BSSID=$(echo "$SCAN" | jq -r ".[$INDEX].bssid // \"UNKNOWN\"")
    RSSI=$(echo "$SCAN" | jq -r ".[$INDEX].rssi // \"UNKNOWN\"")
    FREQ=$(echo "$SCAN" | jq -r ".[$INDEX].frequency_mhz // \"UNKNOWN\"")
    CAPS=$(echo "$SCAN" | jq -r ".[$INDEX].capabilities // \"\"")

    SECURITY=$(get_security "$CAPS")

    # ---------- WPS detection ----------
    if echo "$CAPS" | grep -qi "WPS"; then
        WPS="ENABLED"
    else
        WPS="NOT DETECTED"
    fi

    # ---------- Channel calculation ----------
    CHANNEL="UNKNOWN"

    if [[ "$FREQ" =~ ^[0-9]+$ ]]; then

        if [ "$FREQ" -ge 2412 ] && [ "$FREQ" -le 2484 ]; then
            if [ "$FREQ" -eq 2484 ]; then
                CHANNEL="14"
            else
                CHANNEL=$(( (FREQ - 2407) / 5 ))
            fi

        elif [ "$FREQ" -ge 5000 ] && [ "$FREQ" -le 5900 ]; then
            CHANNEL=$(( (FREQ - 5000) / 5 ))

        elif [ "$FREQ" -ge 5955 ] && [ "$FREQ" -le 7125 ]; then
            CHANNEL=$(( (FREQ - 5950) / 5 ))
        fi
    fi

    # ---------- Information screen ----------
    clear

    echo -e "${CYAN}"
    echo "╔══════════════════════════════════════════════╗"
    echo "║                 INFORMATION                  ║"
    echo "╚══════════════════════════════════════════════╝"
    echo -e "${RESET}"

    echo
    echo -e "${WHITE}SSID:${RESET}        $SSID"
    echo -e "${WHITE}BSSID:${RESET}       $BSSID"
    echo -e "${WHITE}ENCRYPTION:${RESET}  $SECURITY"

    if [ "$SECURITY" = "OPEN" ]; then
        echo -e "${GREEN}PASSWORD:${RESET}    NOT REQUIRED"
    else
        echo -e "${RED}PASSWORD:${RESET}    UNKNOWN"
    fi

    if [ "$WPS" = "ENABLED" ]; then
        echo -e "${GREEN}WPS:${RESET}         ENABLED"
    else
        echo -e "${YELLOW}WPS:${RESET}         NOT DETECTED"
    fi

    echo -e "${WHITE}SIGNAL:${RESET}       $RSSI dBm"
    echo -e "${WHITE}FREQUENCY:${RESET}    $FREQ MHz"
    echo -e "${WHITE}CHANNEL:${RESET}      $CHANNEL"

    echo
    echo -e "${GRAY}──────────────────────────────────────────────${RESET}"

    echo
    echo -e "${CYAN}CAPABILITIES:${RESET}"

    if [ -n "$CAPS" ]; then
        echo "$CAPS"
    else
        echo "UNKNOWN"
    fi

    echo
    echo -e "${GRAY}──────────────────────────────────────────────${RESET}"
    echo
    echo -e "${WHITE}[ENTER]${RESET} Back to scan"
    echo -e "${WHITE}[Q]${RESET}     Exit"

    read -r ACTION

    if [[ "$ACTION" == "q" || "$ACTION" == "Q" ]]; then
        clear
        exit 0
    fi

done
