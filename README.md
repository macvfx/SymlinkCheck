# Symbolic Link Analyzer - Quick Start

A bash script that finds broken symbolic links and helps you fix them by locating matching files.

## Quick Install

```bash
# Download and make executable
chmod +x symlink-check-v5.sh          # For Bash 4.0+
chmod +x symlink-check-legacy-v5.sh   # For Bash 3.2+ (macOS)
```

## Usage

```bash
# Basic usage
./symlink-check-v5.sh [directory] [exclusions] [output_dir]
```

### Examples

**Analyze current directory:**
```bash
./symlink-check-v5.sh .
```

**Analyze specific directory:**
```bash
./symlink-check-v5.sh /path/to/folder
```

**Exclude files (dotfiles auto-excluded):**
```bash
./symlink-check-v5.sh /data "*.tmp,*.cache,*.bak"
```

**Custom output location:**
```bash
./symlink-check-v5.sh /data "" /tmp/analysis
```

**Full example:**
```bash
./symlink-check-v5.sh ~/Documents "*.log,temp_*" ./results
```

## What It Does

1. **Catalogs all files** with detailed metadata (size, permissions, type)
2. **Detects broken symbolic links** (handles relative & absolute paths)
3. **Searches for matches** to fix broken links
4. **Exports to CSV** for easy analysis

## Output Files

Results saved to `./symlink_analysis/<folder_name>/` (or custom location):

- `file_catalog.csv` - All files with human-readable sizes
- `broken_symlinks.csv` - List of broken links
- `possible_matches.csv` - Files that might fix broken links
- `analysis.log` - Detailed execution log

## Example Output

```
================================
     ANALYSIS SUMMARY
================================

Search Path: /Users/you/Documents
Total Files Cataloged: 1,245
Video Files: 23
Valid Symbolic Links: 12
Broken Symbolic Links: 3
Possible Matches Found: 2

Output Files:
  - File Catalog: ./symlink_analysis/Documents/file_catalog.csv
  - Broken Links: ./symlink_analysis/Documents/broken_symlinks.csv
  - Matches: ./symlink_analysis/Documents/possible_matches.csv
```

## CSV Format

**file_catalog.csv:**
```csv
Path,Type,Size_Bytes,Size_Human,Permissions,Owner,Modified,File_Type,Is_Video
"/path/video.mov","file","5994742","5.72 MB","-rw-------","user","Jan 2 15:38:44 2026","ISO Media, QuickTime","yes"
```

**broken_symlinks.csv:**
```csv
Symlink_Path,Target_Path,Target_Basename,Symlink_Dir,Status
"/path/link.txt","missing.txt","missing.txt","/path","BROKEN"
```

**possible_matches.csv:**
```csv
Broken_Symlink,Original_Target,Possible_Match,Match_Location,Match_Size,Similarity
"/path/link.txt","missing.txt","/other/missing.txt","/other/missing.txt","1024","EXACT_NAME"
```

## Features

✅ Auto-excludes dotfiles (`.DS_Store`, `.git`, etc.)
✅ Custom exclusion patterns
✅ Human-readable file sizes (KB, MB, GB, TB)
✅ Identifies video files
✅ Fast (excludes directories from catalog)
✅ Custom output directory
✅ Color-coded terminal output
✅ Handles both macOS and Linux

## Which Script?

Check your bash version:
```bash
bash --version
```

| Script | Needs | Colour | Use when |
|---|---|---|---|
| `symlink-check-v5.sh` | Bash 4.0+ | yes | You have a modern Bash (Homebrew, most Linux) |
| `symlink-check-legacy-v5.sh` | Bash 3.2+ | yes | Stock macOS, running interactively |
| `symlink-check-legacy-v6-no-colour.sh` | Bash 3.2+ | no | Stock macOS, redirecting into a log file |

All three produce the same CSVs. The differences are environmental, not functional.

### legacy vs non-legacy

macOS still ships Bash **3.2** — frozen in 2007, when Bash moved to GPLv3 — so a script
that assumes Bash 4 will not run on a stock Mac. That single constraint is what the
`legacy` variants exist for, and the shebangs reflect it: `#!/usr/bin/env bash` picks up
a newer Bash from your PATH, while `#!/bin/bash` deliberately takes the system one.

The feature that forces the split is associative arrays (`declare -A`), added in Bash 4
and used by `symlink-check-v5.sh` to hold broken links while it scans.

Working around it is not a one-line substitution, which is why the legacy script is
~28 lines longer:

| | `symlink-check-v5.sh` | `symlink-check-legacy-v5.sh` |
|---|---|---|
| Broken-link store | `declare -A` in memory | temp file `.broken_symlinks.tmp` |
| Loop input | `done < <(find …)` | `find … \| while …` |
| Loop body runs in | the current shell | a **subshell** |
| Running total | survives the loop | discarded — recounted afterwards from the CSV |

The last row is the consequence worth knowing about. Piping into a `while` loop puts the
loop body in a subshell, so any counter incremented inside it is gone once the loop ends.
The legacy script compensates by recomputing the total from its own output:

```bash
broken_count=$(grep ',"BROKEN"$' "$BROKEN_LINKS_FILE" | wc -l | tr -d ' ')
```

and passes the link data itself out through the temp file. In other words, the legacy
version routes through files everything the Bash 4 version keeps in variables.

That restructure was a choice rather than a requirement — process substitution
(`< <(…)`) works fine in Bash 3.2 — and it is the more fragile of the two designs, since
the count now depends on the CSV's exact quoting rather than on a variable. It is correct
as written; just be aware of the coupling if you edit the CSV format.

### v5 vs v6

`symlink-check-legacy-v6-no-colour.sh` is `legacy-v5` with the ANSI escape sequences
removed. Same logic, same output files. Use it when the terminal output is being
redirected somewhere that would otherwise fill up with escape codes.

## Common Use Cases

**Find all broken links in home directory:**
```bash
./symlink-check-v5.sh ~
```

**Analyze project, exclude build files:**
```bash
./symlink-check-v5.sh ./myproject "node_modules,*.o,*.pyc"
```

**Temporary analysis (clean up later):**
```bash
./symlink-check-v5.sh /data "" /tmp/check
rm -rf /tmp/check
```

**Multiple directories (separate results):**
```bash
./symlink-check-v5.sh /data1 "" ./analysis/data1
./symlink-check-v5.sh /data2 "" ./analysis/data2
```

## Tips

- Use empty string `""` for exclusions parameter if you want default output but need to specify output directory
- All dotfiles/directories are automatically excluded
- Results include both byte counts and human-readable sizes
- CSV files open in Excel, Numbers, Google Sheets

## More Info

- Full documentation: See `README.md`
- Version history: See `EVOLUTION.md`
- All versions available for different needs (v1-v5)

## Origin, and what happened next

These scripts were written to answer a narrow question before archiving a project: *are
any of these symbolic links broken, and if so, where did the files go?* Broken links are
easy to create and easy to miss — they survive a copy, they look fine in Finder, and the
damage only surfaces later when the archive is restored and the media does not come back.

They were also a testbed. The idea was prototyped further as a small macOS app, mostly to
see whether the workflow was worth a GUI. That prototype is not released; it is kept as a
reference rather than a product, which is why nothing here links to it.

**The work carried on in the MHL-based apps instead.** The clearest descendant is
**Folder Copy Compare**, which grew a *Broken Symlink Recovery* workflow: it flags broken
links found during a comparison, scans recovery roots you nominate, ranks candidate
replacements by confidence, and relinks only after you review them. That is a direct
continuation of what `possible_matches.csv` does here — the same basename-matching idea,
with the review step made explicit.

A note on scope, since "handles symlinks" means different things across those apps:
**CopyTrust**'s symlink handling is a security control — it blocks symlink-based path
escapes during ingest and records them as a blocked-file reason, which is a different
concern from archive hygiene. The broken-link *recovery* feature is Folder Copy Compare's.

Documentation for those apps lives at [macvfx/MHL](https://github.com/macvfx/MHL).

### So which should you use?

These scripts are still the right tool when you want a quick, dependency-free answer on
any Mac or Linux box, or CSVs to work through yourself. Reach for Folder Copy Compare
when you want the fixing part handled interactively rather than by hand.
