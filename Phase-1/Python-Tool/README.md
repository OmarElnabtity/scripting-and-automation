# IntegrityGuard – File Integrity Checker

## Objective

The goal of this tool is to detect unauthorised or unexpected changes to files. It first records a "baseline" of SHA-256 hashes for every file in a directory. Later, it compares the directory against that baseline and reports which files were **modified**, **added**, or **deleted**.

File integrity monitoring is a common security practice. For example, an attacker who edits a configuration file (such as `sshd_config`) or drops a new script on a server will change the folder's fingerprints, and this tool will highlight it.

The tool is written in Python, is intended for beginners, and should be used **only on files and systems you own or are authorised to monitor**.

## Features

- Two simple commands: `baseline` (record the current state) and `check` (compare against it)
- Uses SHA-256 hashing, so even a one-byte change in a file is detected
- Scans the chosen directory and all of its sub-folders
- Reports **modified**, **new**, and **deleted** files with a summary count
- Saves the baseline as a readable JSON file
- Optional report file (`-r`) for keeping a record of each check
- Files are read in small blocks, so large files do not use excessive memory
- Unreadable files (for example, permission problems) are skipped with a warning instead of crashing the tool
- Basic error handling for missing directories, missing or corrupted baseline files, and write failures
- Exit codes (`0` no changes, `1` changes found, `2` error) so the tool can be used inside other scripts or scheduled jobs
- Built-in help menu (`-h`)

## Requirements

- Python 3.6 or later
- Linux, macOS, or Windows
- No external libraries are needed (only the Python standard library: `argparse`, `hashlib`, `json`, `os`, `sys`, `datetime`)

Check your Python version with:

```bash
python3 --version
```

## How to Run

1. Open a terminal in the `Python-Tool` folder.
2. Create a baseline of the directory you want to monitor:

   ```bash
   python3 tool.py baseline <directory>
   ```

3. Later, check the directory for changes:

   ```bash
   python3 tool.py check <directory>
   ```

### Commands and options

| Command / Option | Description |
|------------------|-------------|
| `baseline <directory>` | Scans the directory and creates the baseline file |
| `check <directory>` | Compares the directory with the baseline and reports differences |
| `-b`, `--baseline <file>` | Baseline file to create or read (default: `baseline.json`) |
| `-r`, `--report <file>` | (`check` only) Also save the report to a text file |
| `-h`, `--help` | Show the help menu |

## Example Usage

```bash
# Show the help menu
python3 tool.py -h

# Create a baseline for a folder
python3 tool.py baseline /etc/ssh -b ssh_baseline.json

# Check the folder against the baseline
python3 tool.py check /etc/ssh -b ssh_baseline.json

# Check and save the report to a file
python3 tool.py check ./my_folder -r report.txt

# Use the exit code inside a script
python3 tool.py check ./my_folder && echo "Folder is clean"
```

> Note: some system folders such as `/etc` contain files that only root can read. Unreadable files are skipped with a warning, or the tool can be run with `sudo`.

## Example Output

The following output comes from a test folder containing four files. After the baseline was created, `configs/ssh.conf` was edited, `backdoor.sh` was added, and `old.log` was deleted.

**Creating the baseline:**

```text
$ python3 tool.py baseline /tmp/demo
[*] Scanning '/tmp/demo' ...
[+] Baseline created with 4 file(s).
[+] Baseline saved to: baseline.json
```

**Checking with no changes:**

```text
$ python3 tool.py check /tmp/demo
[*] Checking '/tmp/demo' against 'baseline.json' ...
=======================================================
IntegrityGuard v1.0 - Check Report
=======================================================
Directory      : /tmp/demo
Baseline date  : 2026-12-02 16:05:48
Check date     : 2026-12-02 16:05:48
-------------------------------------------------------
MODIFIED (0):
  (none)
NEW (0):
  (none)
DELETED (0):
  (none)
-------------------------------------------------------
Unchanged files: 4
Total changes  : 0
[+] No changes detected. All files match the baseline.
```

**Checking after changes were made:**

```text
$ python3 tool.py check /tmp/demo -r report.txt
[*] Checking '/tmp/demo' against 'baseline.json' ...
=======================================================
IntegrityGuard v1.0 - Check Report
=======================================================
Directory      : /tmp/demo
Baseline date  : 2026-12-02 16:05:48
Check date     : 2026-12-02 16:05:48
-------------------------------------------------------
MODIFIED (1):
  - configs/ssh.conf
NEW (1):
  - backdoor.sh
DELETED (1):
  - old.log
-------------------------------------------------------
Unchanged files: 2
Total changes  : 3
[+] Report saved to: report.txt
[!] Changes detected. Please review the files listed above.
```

**Error handling examples:**

```text
$ python3 tool.py baseline /nope
[-] The path '/nope' does not exist.

$ python3 tool.py check /tmp/demo -b missing.json
[-] Baseline file 'missing.json' not found. Run the 'baseline' command first.

$ python3 tool.py check /tmp/demo -b bad.json
[-] 'bad.json' is not a valid baseline file (corrupted JSON).
```

## Challenges Faced

- **Handling large files.** Reading a whole file into memory at once can be a problem for big files, so the tool reads and hashes them in 64 KB blocks.
- **Designing the baseline format.** JSON was chosen because it is easy to read, easy to debug, and supported directly by Python. Storing relative paths means the baseline still makes sense even if the folder is moved.
- **Avoiding false results.** The baseline and report files could be inside the folder being scanned and would then appear as "changes", so the tool deliberately excludes them. Symbolic links are also ignored to avoid hashing files outside the chosen folder.
- **Dealing with unreadable files.** Some files cause permission errors. Instead of stopping the whole scan, the tool prints a warning, skips the file, and reports how many were skipped.
- **Validating the baseline file.** A missing, corrupted, or unrelated JSON file could crash the tool, so the structure is checked before use and a clear message is shown.
- **Making the tool usable in automation.** Meaningful exit codes were added so other scripts can react to the result without reading the text output.

## Future Improvements

- Choose the hashing algorithm (for example SHA-512)
- Exclude files or folders with patterns such as `*.log`
- Detect changes to file permissions, ownership, and modification time
- Update the baseline automatically after approved changes
- Send an email or desktop alert when changes are detected
- Run checks on a schedule using `cron`
- Export reports as CSV or HTML
- Support monitoring several directories in a single run
