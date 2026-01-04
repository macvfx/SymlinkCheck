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

Search Path: /Users/xavier/Documents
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

- **Bash 4.0+**: Use `symlink-check-v5.sh`
- **Bash 3.2 (macOS default)**: Use `symlink-check-legacy-v5.sh`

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
