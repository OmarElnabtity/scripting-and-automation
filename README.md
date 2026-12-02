# Scripting and Automation

A growing collection of beginner-friendly Linux, cybersecurity, and automation tools written in Bash and Python. Every tool is a small, working command-line program with clear output, basic error handling, a built-in help option, and formal comments that explain how and why the code works.

## About This Repository

### Why it was made

This repository was created to build practical scripting skills by turning common security and system-administration tasks into reusable tools. Instead of running many commands by hand, each tool automates a real task, and each one is documented so that it can be understood, run, and improved by someone who is still learning.

### What the work focuses on

- Writing functional tools that solve a real problem, not only demonstration scripts
- Accepting user input and command-line arguments
- Handling errors gracefully instead of crashing
- Producing clear, readable output
- Writing clean code with meaningful comments
- Documenting every tool so that it can be reproduced

### How the repository is organised

Work is grouped into top-level directories. Each directory has its own section below with a table describing the tools inside it, and every tool folder contains its script and its own README (objective, features, requirements, usage, example output, challenges, and future improvements).

## Repository Contents

| Directory | Description |
|-----------|-------------|
| [`Phase-1`](Phase-1/) | Foundations: one Bash tool and one Python tool for cybersecurity and automation |

---

## Phase-1

Builds the core scripting foundations with one tool in each language. Both tools accept command-line arguments, handle errors, give clear output, and include a help option.

| Tool | Language | Introduction | Links |
|------|----------|--------------|-------|
| **ReconKit**<br>Basic Recon Automation Tool | Bash | Automates the first stage of reconnaissance against a domain or IPv4 address. It checks whether the host is online, collects DNS and WHOIS information, inspects HTTP/HTTPS headers (including common security headers), runs an Nmap port scan, and saves a timestamped report. | [Folder](Phase-1/Bash-Tool/) · [Script](Phase-1/Bash-Tool/tool.sh) · [Docs](Phase-1/Bash-Tool/README.md) |
| **IntegrityGuard**<br>File Integrity Checker | Python 3 | Detects unexpected file changes. It records a baseline of SHA-256 hashes for a directory, then compares the directory against it later and reports modified, new, and deleted files. It uses only the standard library and returns exit codes for use in other scripts. | [Folder](Phase-1/Python-Tool/) · [Script](Phase-1/Python-Tool/tool.py) · [Docs](Phase-1/Python-Tool/README.md) |

**Quick start**

```bash
# ReconKit (Bash)
cd Phase-1/Bash-Tool
chmod +x tool.sh
./tool.sh -h

# IntegrityGuard (Python)
cd Phase-1/Python-Tool
python3 tool.py -h
```

---

## Responsible Use

These tools are for learning and authorised testing only. Use them solely on systems and files that you own or have written permission to test. Unauthorised scanning or monitoring may be illegal.

For safe practice, the Nmap project provides `scanme.nmap.org` as a target for light port scanning, and you can always test against your own machine or a virtual lab.

## Author

Created by [OmarElnabtity](https://github.com/OmarElnabtity).
