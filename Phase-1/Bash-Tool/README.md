# ReconKit – Basic Recon Automation Tool

## Objective

The goal of this tool is to automate the first stage of reconnaissance against a single target. Instead of typing several commands by hand (`ping`, `dig`, `whois`, `curl`, `nmap`), the user provides one target and the script runs all of these checks in order, prints clear results, and saves everything to a timestamped report file.

The tool is written in Bash, is intended for beginners, and is meant to be used **only on systems you own or have written permission to test**.

## Features

- Accepts a domain name or an IPv4 address as the target
- Input validation for the target and for custom port lists
- Permission confirmation prompt before any testing begins (can be skipped with `-y`)
- Host availability check using `ping`
- DNS information: A, AAAA, MX, NS and TXT records (reverse lookup for IP addresses)
- WHOIS summary showing only the most useful fields
- HTTP and HTTPS header inspection, including a check for common security headers
  (`Strict-Transport-Security`, `X-Frame-Options`, `X-Content-Type-Options`, `Content-Security-Policy`)
- TCP port scan using `nmap` (top 100 ports by default, or a custom list or range)
- Automatic report saving to a timestamped `.txt` file
- Built-in help menu (`-h`) and basic error handling
- Missing optional tools (`dig`, `whois`, `nmap`) are reported and the related step is skipped instead of crashing the script

## Requirements

| Tool | Purpose | Required? |
|------|---------|-----------|
| `bash` | Runs the script | Yes |
| `ping` | Host availability check | Yes |
| `curl` | HTTP/HTTPS header checks | Yes |
| `dig` | DNS lookups | Optional |
| `whois` | WHOIS lookups | Optional |
| `nmap` | Port scanning | Optional |

On Debian/Ubuntu/Kali, install everything with:

```bash
sudo apt update
sudo apt install iputils-ping curl dnsutils whois nmap
```

Root privileges are **not** needed, because the port scan uses a TCP connect scan (`-sT`).

## How to Run

1. Make the script executable:

   ```bash
   chmod +x tool.sh
   ```

2. Run it with a target:

   ```bash
   ./tool.sh -t <target> [options]
   ```

### Options

| Option | Description |
|--------|-------------|
| `-t <target>` | Target domain or IPv4 address (required) |
| `-o <dir>` | Directory where the report is saved (default: `recon_results`) |
| `-p <ports>` | Ports to scan, e.g. `22,80,443` or `1-1000` (default: top 100 ports) |
| `-s` | Skip the port scan |
| `-y` | Skip the permission confirmation prompt |
| `-h` | Show the help menu |

## Example Usage

```bash
# Show the help menu
./tool.sh -h

# Full recon of a domain you are authorised to test
./tool.sh -t example.com

# Scan a specific range of ports on a lab machine
./tool.sh -t 192.168.1.10 -p 1-1000

# Skip the port scan and save the report in a custom folder
./tool.sh -t example.com -s -o my_reports

# Scan specific ports without the confirmation prompt
./tool.sh -t localhost -p 22,80,443,8080 -y
```

## Example Output

The following output was produced by running `./tool.sh -t localhost -p 22,80,443,8080 -y` on a local test machine with a simple web server listening on port 8080.

```text
ReconKit v1.0
Target : localhost
Date   : 2026-12-01 17:22:48

==================== HOST AVAILABILITY ====================
Result: Host responded to ping (it appears to be online).

==================== DNS INFORMATION ====================
A records:
  (none found)
AAAA records:
  (none found)
MX records:
  (none found)
NS records:
  (none found)
TXT records:
  (none found)

==================== WHOIS INFORMATION ====================
No WHOIS data could be retrieved.

==================== WEB SERVER HEADERS ====================
[http]
  No response on http.
[https]
  No response on https.

==================== PORT SCAN ====================
[*] Scanning ports, this may take a moment...
  Nmap scan report for localhost (127.0.0.1)
  Host is up (0.00026s latency).
  8080/tcp open  http-proxy

[+] Recon complete. Report saved to: recon_results/recon_localhost_20261201_172248.txt
```

Error handling example:

```text
$ ./tool.sh -t 999.1.1.1
[-] Invalid IP address: '999.1.1.1'
```

## Challenges Faced

- **Validating user input safely.** The target is passed to several commands, so it had to be checked first. Regular expressions were used to accept only valid IPv4 addresses and domain names, which also blocks unexpected characters such as `;`.
- **Handling missing tools.** Not every system has `dig`, `whois` or `nmap`. The script checks for each tool and skips the related step with a clear warning instead of failing.
- **Duplicating output to the screen and a file.** Using `tee -a` allowed every result to be displayed and saved to the report at the same time.
- **Running without root.** A SYN scan requires elevated privileges, so a TCP connect scan (`-sT`) was chosen to keep the tool usable by any normal user.
- **Interpreting blocked or filtered results.** Some hosts do not answer `ping`, so the message was worded carefully ("offline *or* blocking ICMP") to avoid giving a misleading result.
- **Cleaning up noisy command output.** Commands like `whois` and `nmap` print a lot of text, so `grep`, `sort` and `head` were used to keep only the useful lines.

## Future Improvements

- Subdomain enumeration using a wordlist
- Service and version detection (`nmap -sV`) as an optional flag
- IPv6 target support
- Additional output formats such as HTML or JSON
- Checking for common files such as `robots.txt` and `sitemap.xml`
- SSL/TLS certificate details (issuer and expiry date)
- Support for scanning multiple targets from a text file
- Verbose and quiet modes for more control over the output
