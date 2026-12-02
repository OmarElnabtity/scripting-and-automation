#!/bin/bash
# =============================================================================
# Tool Name   : ReconKit - Basic Recon Automation Tool
# Description : Automates the first steps of reconnaissance against a single
#               target (domain or IPv4 address) and saves a timestamped report.
# Usage       : ./tool.sh -t <target> [options]     (see ./tool.sh -h)
# Note        : Use this tool ONLY on systems you own or have written
#               permission to test. Unauthorised scanning may be illegal.
# =============================================================================

# Stop on use of undefined variables, which helps catch typing mistakes early.
set -u

# -----------------------------------------------------------------------------
# Default settings (can be changed through command-line options)
# -----------------------------------------------------------------------------
VERSION="1.0"
TARGET=""
OUTPUT_DIR="recon_results"
PORT_OPTION="--top-ports 100"   # By default, scan the 100 most common ports
SKIP_PORTSCAN=false
ASSUME_YES=false

# Colours are only used when the output is a real terminal (not a file/pipe).
if [ -t 1 ]; then
    RED=$'\e[31m'; GREEN=$'\e[32m'; YELLOW=$'\e[33m'; BLUE=$'\e[34m'; RESET=$'\e[0m'
else
    RED=""; GREEN=""; YELLOW=""; BLUE=""; RESET=""
fi

# -----------------------------------------------------------------------------
# Helper functions for printing messages
# -----------------------------------------------------------------------------
info()    { echo "${BLUE}[*]${RESET} $1"; }
success() { echo "${GREEN}[+]${RESET} $1"; }
warn()    { echo "${YELLOW}[!]${RESET} $1"; }
error()   { echo "${RED}[-]${RESET} $1" >&2; }

# Prints a section title and writes it to the report file as well.
section() {
    echo "" | tee -a "$REPORT"
    echo "==================== $1 ====================" | tee -a "$REPORT"
}

# -----------------------------------------------------------------------------
# usage(): displays the help menu
# -----------------------------------------------------------------------------
usage() {
    cat << HELP
ReconKit v$VERSION - Basic Recon Automation Tool

Usage:
  $0 -t <target> [options]

Options:
  -t <target>   Target domain or IPv4 address (required)
  -o <dir>      Directory where the report is saved (default: recon_results)
  -p <ports>    Ports to scan, e.g. 22,80,443 or 1-1000 (default: top 100)
  -s            Skip the port scan (useful for a quick, passive-style check)
  -y            Skip the permission confirmation prompt
  -h            Show this help message

Examples:
  $0 -t example.com
  $0 -t 192.168.1.10 -p 1-1000
  $0 -t example.com -s -o my_reports

Reminder: only test systems you are authorised to test.
HELP
}

# -----------------------------------------------------------------------------
# check_dependencies(): confirms that the required programs are installed.
# Required tools stop the script; optional tools only cause a module to be skipped.
# -----------------------------------------------------------------------------
HAS_DIG=false; HAS_WHOIS=false; HAS_NMAP=false

check_dependencies() {
    local missing=0

    for tool in ping curl; do
        if ! command -v "$tool" > /dev/null 2>&1; then
            error "Required tool '$tool' is not installed."
            missing=1
        fi
    done
    [ "$missing" -eq 1 ] && exit 1

    if command -v dig > /dev/null 2>&1; then HAS_DIG=true; else warn "'dig' not found - DNS lookup will be skipped."; fi
    if command -v whois > /dev/null 2>&1; then HAS_WHOIS=true; else warn "'whois' not found - WHOIS lookup will be skipped."; fi
    if command -v nmap > /dev/null 2>&1; then HAS_NMAP=true; else warn "'nmap' not found - port scan will be skipped."; fi
}

# -----------------------------------------------------------------------------
# validate_target(): accepts only a valid IPv4 address or domain name.
# This also prevents unexpected characters from reaching other commands.
# -----------------------------------------------------------------------------
IS_IP=false

validate_target() {
    local ip_regex='^([0-9]{1,3}\.){3}[0-9]{1,3}$'
    local domain_regex='^([a-zA-Z0-9]([a-zA-Z0-9-]*[a-zA-Z0-9])?\.)+[a-zA-Z]{2,}$'

    if [[ "$TARGET" =~ $ip_regex ]]; then
        # Each of the four numbers must be between 0 and 255.
        IFS='.' read -r a b c d <<< "$TARGET"
        for octet in $a $b $c $d; do
            if [ "$octet" -gt 255 ]; then
                error "Invalid IP address: '$TARGET'"
                exit 1
            fi
        done
        IS_IP=true
    elif [[ "$TARGET" =~ $domain_regex ]] || [ "$TARGET" = "localhost" ]; then
        IS_IP=false
    else
        error "Invalid target: '$TARGET'. Please enter a domain (example.com) or an IPv4 address."
        exit 1
    fi
}

# -----------------------------------------------------------------------------
# confirm_permission(): asks the user to confirm they are allowed to test.
# -----------------------------------------------------------------------------
confirm_permission() {
    [ "$ASSUME_YES" = true ] && return
    warn "Only continue if you own '$TARGET' or have written permission to test it."
    read -r -p "Do you have permission to test this target? (y/N): " answer
    case "$answer" in
        [yY]|[yY][eE][sS]) ;;
        *) error "Permission not confirmed. Exiting."; exit 1 ;;
    esac
}

# -----------------------------------------------------------------------------
# Module 1: Host availability check using ping
# -----------------------------------------------------------------------------
check_host() {
    section "HOST AVAILABILITY"
    if ping -c 3 -W 2 "$TARGET" > /dev/null 2>&1; then
        echo "Result: Host responded to ping (it appears to be online)." | tee -a "$REPORT"
    else
        echo "Result: No ping reply. The host may be offline or blocking ICMP." | tee -a "$REPORT"
    fi
}

# -----------------------------------------------------------------------------
# Module 2: DNS lookup (forward records for domains, reverse lookup for IPs)
# -----------------------------------------------------------------------------
dns_lookup() {
    section "DNS INFORMATION"
    if [ "$HAS_DIG" = false ]; then
        echo "Skipped (dig is not installed)." | tee -a "$REPORT"
        return
    fi

    if [ "$IS_IP" = true ]; then
        echo "Reverse lookup (PTR):" | tee -a "$REPORT"
        dig +short -x "$TARGET" | sed 's/^/  /' | tee -a "$REPORT"
    else
        for record in A AAAA MX NS TXT; do
            echo "$record records:" | tee -a "$REPORT"
            result=$(dig +short "$record" "$TARGET")
            if [ -z "$result" ]; then
                echo "  (none found)" | tee -a "$REPORT"
            else
                echo "$result" | sed 's/^/  /' | tee -a "$REPORT"
            fi
        done
    fi
}

# -----------------------------------------------------------------------------
# Module 3: WHOIS lookup (only the most useful fields are displayed)
# -----------------------------------------------------------------------------
whois_lookup() {
    section "WHOIS INFORMATION"
    if [ "$HAS_WHOIS" = false ]; then
        echo "Skipped (whois is not installed)." | tee -a "$REPORT"
        return
    fi

    result=$(whois "$TARGET" 2>/dev/null \
        | grep -iE "^(Domain Name|Registrar:|Creation Date|Registry Expiry Date|Name Server|OrgName|Organization|NetName|Country)" \
        | sort -u | head -n 15)

    if [ -z "$result" ]; then
        echo "No WHOIS data could be retrieved." | tee -a "$REPORT"
    else
        echo "$result" | sed 's/^/  /' | tee -a "$REPORT"
    fi
}

# -----------------------------------------------------------------------------
# Module 4: HTTP/HTTPS headers and a basic security-header check
# -----------------------------------------------------------------------------
http_check() {
    section "WEB SERVER HEADERS"

    for scheme in http https; do
        echo "[$scheme]" | tee -a "$REPORT"
        headers=$(curl -s -I --max-time 10 "$scheme://$TARGET" 2>/dev/null | tr -d '\r')

        if [ -z "$headers" ]; then
            echo "  No response on $scheme." | tee -a "$REPORT"
            continue
        fi

        # Show the status line and a few informative headers.
        echo "$headers" | grep -iE "^(HTTP/|Server:|X-Powered-By:|Content-Type:|Location:)" \
            | sed 's/^/  /' | tee -a "$REPORT"

        # Only HTTPS responses are checked for security headers.
        if [ "$scheme" = "https" ]; then
            echo "  Security header check:" | tee -a "$REPORT"
            for h in Strict-Transport-Security X-Frame-Options X-Content-Type-Options Content-Security-Policy; do
                if echo "$headers" | grep -qi "^$h:"; then
                    echo "    [present] $h" | tee -a "$REPORT"
                else
                    echo "    [missing] $h" | tee -a "$REPORT"
                fi
            done
        fi
    done
}

# -----------------------------------------------------------------------------
# Module 5: Port scan using nmap (TCP connect scan, no root privileges needed)
# -----------------------------------------------------------------------------
port_scan() {
    section "PORT SCAN"
    if [ "$SKIP_PORTSCAN" = true ]; then
        echo "Skipped by user (-s option)." | tee -a "$REPORT"
        return
    fi
    if [ "$HAS_NMAP" = false ]; then
        echo "Skipped (nmap is not installed)." | tee -a "$REPORT"
        return
    fi

    info "Scanning ports, this may take a moment..."
    # $PORT_OPTION is intentionally unquoted so it splits into separate arguments.
    # shellcheck disable=SC2086
    nmap -sT -Pn --open $PORT_OPTION "$TARGET" 2>/dev/null \
        | grep -E "^[0-9]+/|^Nmap scan report|Host is up" \
        | sed 's/^/  /' | tee -a "$REPORT"
}

# -----------------------------------------------------------------------------
# Read the command-line options
# -----------------------------------------------------------------------------
while getopts ":t:o:p:syh" opt; do
    case "$opt" in
        t) TARGET="$OPTARG" ;;
        o) OUTPUT_DIR="$OPTARG" ;;
        p)
            # Only digits, commas, and hyphens are allowed in the port list.
            if [[ ! "$OPTARG" =~ ^[0-9,-]+$ ]]; then
                error "Invalid port format. Use something like 22,80,443 or 1-1000."
                exit 1
            fi
            PORT_OPTION="-p $OPTARG"
            ;;
        s) SKIP_PORTSCAN=true ;;
        y) ASSUME_YES=true ;;
        h) usage; exit 0 ;;
        :) error "Option -$OPTARG requires a value."; usage; exit 1 ;;
        \?) error "Unknown option: -$OPTARG"; usage; exit 1 ;;
    esac
done

# A target is mandatory; show the help text if it was not provided.
if [ -z "$TARGET" ]; then
    error "No target specified."
    usage
    exit 1
fi

# -----------------------------------------------------------------------------
# Main program flow
# -----------------------------------------------------------------------------
validate_target
check_dependencies
confirm_permission

# Create the output folder and a report file named after the target and time.
mkdir -p "$OUTPUT_DIR" || { error "Cannot create directory '$OUTPUT_DIR'."; exit 1; }
REPORT="$OUTPUT_DIR/recon_${TARGET}_$(date +%Y%m%d_%H%M%S).txt"
: > "$REPORT" || { error "Cannot write to '$REPORT'."; exit 1; }

echo "ReconKit v$VERSION" | tee -a "$REPORT"
echo "Target : $TARGET" | tee -a "$REPORT"
echo "Date   : $(date '+%Y-%m-%d %H:%M:%S')" | tee -a "$REPORT"

check_host
dns_lookup
whois_lookup
http_check
port_scan

echo "" | tee -a "$REPORT"
success "Recon complete. Report saved to: $REPORT"
