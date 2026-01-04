# Script Evolution Guide

This document tracks the evolution of the Symbolic Link Analyzer scripts from v1 through v5, documenting all features added, optimizations made, and changes implemented in each version.

## Version History Overview

| Version | Release Focus | Key Features Added |
|---------|---------------|-------------------|
| **v1** | Core Functionality | Basic file cataloging, symlink detection, file matching |
| **v2** | Exclusions | Automatic dotfile exclusion, custom pattern filtering |
| **v3** | Performance | Directory exclusion, optimized file type detection |
| **v4** | Usability | Human-readable file sizes (KB, MB, GB, TB) |
| **v5** | Flexibility | Custom output directory argument |

---

## Version 1 (v1) - Initial Release

**Scripts:** `symlink-check.sh`, `symlink-check-legacy.sh`

### Core Features
- ✅ Complete file cataloging with metadata
- ✅ File type detection using `file` command
- ✅ Video file identification (QuickTime, MP4, ISO Media)
- ✅ Broken symbolic link detection
- ✅ Handles relative and absolute symlink paths
- ✅ Smart file matching for broken symlinks
- ✅ CSV export for all data
- ✅ Color-coded terminal output
- ✅ Detailed logging

### CSV Structure (v1)
```csv
Path,Type,Size,Permissions,Owner,Modified,File_Type,Is_Video
```

### Usage
```bash
./symlink-check.sh [path]
./symlink-check-legacy.sh [path]
```

### Technical Details
- **Modern version**: Uses Bash 4.0+ associative arrays
- **Legacy version**: Uses temporary files for Bash 3.2 compatibility
- **Output location**: `./symlink_analysis/<basename>/`
- **Catalogs**: All files, directories, and symlinks

### Limitations
- Includes all files (even `.DS_Store`, `.git`, etc.)
- No way to exclude unwanted files
- Catalogs directories (slower for large trees)
- File sizes only in bytes
- Fixed output directory location

---

## Version 2 (v2) - Exclusion Features

**Scripts:** `symlink-check-v2.sh`, `symlink-check-legacy-v2.sh`

### New Features
- ✅ **Automatic dotfile exclusion** - Skips files starting with `.`
- ✅ **Automatic dot directory exclusion** - Skips directories like `.git/`, `.cache/`
- ✅ **Custom exclusion patterns** - Optional comma-separated patterns

### What Changed
- Added `should_exclude()` function
- Added `EXCLUDE_PATTERNS` parameter (2nd argument)
- Exclusion checks applied at 4 locations:
  1. File catalog loop
  2. Symlink detection loop
  3. Exact match search
  4. Case-insensitive match search

### Usage
```bash
./symlink-check-v2.sh [path] [exclude_patterns]

# Examples:
./symlink-check-v2.sh Test "*.mp4,*.tmp"
./symlink-check-v2.sh Test "cache,*.bak"
```

### Pattern Matching
- Uses shell glob syntax
- Matches against basename only
- Wildcards supported: `*` (any chars), `?` (single char)

### Example Results
- **v1**: 17 files (includes `.DS_Store`)
- **v2**: 15 files (excludes dotfiles automatically)
- **v2 with patterns**: 13 files (excludes dotfiles + custom patterns)

### Technical Details
- Exclusion patterns logged in `analysis.log`
- Compatible with both Bash 4.0+ and Bash 3.2+

---

## Version 3 (v3) - Performance Optimizations

**Scripts:** `symlink-check-v3.sh`, `symlink-check-legacy-v3.sh`

### New Features
- ✅ **Directory exclusion from catalog** - Only catalogs files and symlinks
- ✅ **Optimized file type detection** - Skips `file` command for symlinks
- ✅ **Reduced path operations** - Minimized unnecessary `cd` and `pwd` calls

### What Changed

#### 1. Directory Exclusion
**Before (v2):**
```bash
find "$SEARCH_PATH" -print0
```

**After (v3):**
```bash
find "$SEARCH_PATH" \( -type f -o -type l \) -print0
```

**Impact**: Only finds files (`-type f`) and symlinks (`-type l`), skipping all directories

#### 2. Optimized File Type Detection
**Before (v2):**
```bash
file_type=$(file -b "$filepath" 2>/dev/null || echo "unknown")
# Always runs for every entry
```

**After (v3):**
```bash
if [[ -L "$filepath" ]]; then
    file_type="symbolic link"  # Skip file command
    is_video="no"
elif [[ -f "$filepath" ]]; then
    file_type=$(file -b "$filepath" 2>/dev/null || echo "unknown")
    # Video detection logic...
fi
```

**Impact**: Eliminates expensive `file` command calls for symlinks

### Performance Improvements
| Metric | v2 | v3 | Improvement |
|--------|----|----|-------------|
| Files cataloged | 15 | 11 | 27% reduction |
| `file` commands | 15 | 8 | 47% reduction |
| Directory entries | 4 | 0 | 100% elimination |

### Usage
```bash
# Same as v2, just faster
./symlink-check-v3.sh Test
./symlink-check-v3.sh Test "*.mp4,*.tmp"
```

### Technical Details
- Maintains all v2 features (exclusions, video detection)
- No change to CSV structure
- Compatible with both Bash 4.0+ and Bash 3.2+

---

## Version 4 (v4) - Human-Readable Sizes

**Scripts:** `symlink-check-v4.sh`, `symlink-check-legacy-v4.sh`

### New Features
- ✅ **Human-readable file sizes** - Automatic conversion to KB, MB, GB, TB
- ✅ **Dual size columns** - Both bytes and human-readable format
- ✅ **Automatic unit selection** - Chooses most appropriate unit

### What Changed

#### 1. New Function: `human_readable_size()`

**Modern version (uses `bc`):**
```bash
human_readable_size() {
    local bytes=$1
    local units=("B" "KB" "MB" "GB" "TB")
    local unit_index=0
    local size=$bytes

    while (( $(echo "$size >= 1024" | bc -l) )) && (( unit_index < 4 )); do
        size=$(echo "scale=2; $size / 1024" | bc)
        unit_index=$((unit_index + 1))
    done

    if (( unit_index == 0 )); then
        echo "${bytes} B"
    else
        printf "%.2f %s\n" "$size" "${units[$unit_index]}"
    fi
}
```

**Legacy version (uses `awk`):**
```bash
human_readable_size() {
    local bytes=$1
    local units=("B" "KB" "MB" "GB" "TB")
    local unit_index=0
    local size=$bytes

    while [ $(echo "$size" | awk '{print ($1 >= 1024)}') -eq 1 ] && [ $unit_index -lt 4 ]; do
        size=$(echo "$size" | awk '{printf "%.2f", $1 / 1024}')
        unit_index=$((unit_index + 1))
    done

    if [ $unit_index -eq 0 ]; then
        echo "${bytes} B"
    else
        echo "$size ${units[$unit_index]}"
    fi
}
```

#### 2. Updated CSV Structure

**Before (v3):**
```csv
Path,Type,Size,Permissions,Owner,Modified,File_Type,Is_Video
"Test/video.mov","file","5994742","-rw-------","user","Jan 2 15:38:44 2026","ISO Media...","yes"
```

**After (v4):**
```csv
Path,Type,Size_Bytes,Size_Human,Permissions,Owner,Modified,File_Type,Is_Video
"Test/video.mov","file","5994742","5.72 MB","-rw-------","user","Jan 2 15:38:44 2026","ISO Media...","yes"
```

### Size Conversion Examples

| Bytes | Human-Readable | Unit Selected |
|-------|----------------|---------------|
| 0 | 0 B | Bytes |
| 512 | 512 B | Bytes |
| 1024 | 1.00 KB | Kilobytes |
| 1536 | 1.50 KB | Kilobytes |
| 5994742 | 5.72 MB | Megabytes |
| 1073741824 | 1.00 GB | Gigabytes |

### Usage
```bash
# Same usage as v3
./symlink-check-v4.sh Test
./symlink-check-v4.sh Test "*.tmp,*.bak"
```

### Benefits
- **Easier to read**: "5.72 MB" vs "5994742"
- **Quick identification**: Instantly spot large files
- **Excel/Sheets friendly**: Can sort by either column
- **Preserves precision**: Original byte value still available

### Technical Details
- Uses 1024 as conversion factor (binary units)
- Displays 2 decimal places for non-byte units
- Maximum unit: TB (terabytes)
- Compatible with both Bash 4.0+ and Bash 3.2+

---

## Version 5 (v5) - Custom Output Directory ⭐ **Latest**

**Scripts:** `symlink-check-v5.sh`, `symlink-check-legacy-v5.sh`

### New Features
- ✅ **Custom output directory argument** - Specify where to save results
- ✅ **Flexible output location** - Absolute or relative paths supported
- ✅ **Backwards compatible** - Still uses default location if not specified

### What Changed

#### 1. Added Output Directory Parameter

**Before (v4):**
```bash
SEARCH_PATH="${1:-.}"
EXCLUDE_PATTERNS="${2:-}"
SEARCH_BASENAME=$(basename "$(cd "$SEARCH_PATH" 2>/dev/null && pwd)" || basename "$SEARCH_PATH")
OUTPUT_DIR="./symlink_analysis/${SEARCH_BASENAME}"
```

**After (v5):**
```bash
SEARCH_PATH="${1:-.}"
EXCLUDE_PATTERNS="${2:-}"
OUTPUT_DIR_ARG="${3:-}"

SEARCH_BASENAME=$(basename "$(cd "$SEARCH_PATH" 2>/dev/null && pwd)" || basename "$SEARCH_PATH")
if [[ -n "$OUTPUT_DIR_ARG" ]]; then
    OUTPUT_DIR="$OUTPUT_DIR_ARG"
else
    OUTPUT_DIR="./symlink_analysis/${SEARCH_BASENAME}"
fi
```

### Usage

```bash
./symlink-check-v5.sh [path] [exclude_patterns] [output_dir]

# Default output (backward compatible)
./symlink-check-v5.sh Test
# Output: ./symlink_analysis/Test/

# With exclusions, default output
./symlink-check-v5.sh Test "*.tmp,*.bak"
# Output: ./symlink_analysis/Test/

# Custom absolute path
./symlink-check-v5.sh Test "*.mp4" /tmp/analysis
# Output: /tmp/analysis/

# Custom relative path
./symlink-check-v5.sh Test "" ./my_results
# Output: ./my_results/

# No exclusions, custom output (use empty string)
./symlink-check-v5.sh Test "" /custom/location
# Output: /custom/location/
```

### Use Cases

| Scenario | Command | Output Location |
|----------|---------|-----------------|
| Quick local analysis | `./symlink-check-v5.sh Test` | `./symlink_analysis/Test/` |
| Temporary analysis | `./symlink-check-v5.sh Test "" /tmp/check` | `/tmp/check/` |
| Network storage | `./symlink-check-v5.sh /data "" /mnt/reports` | `/mnt/reports/` |
| Project-specific | `./symlink-check-v5.sh Test "" ./analysis` | `./analysis/` |
| Multiple targets | `./symlink-check-v5.sh Folder1 "" ./results/folder1` | `./results/folder1/` |

### Benefits
- **Flexibility**: Save results anywhere
- **Temporary storage**: Use `/tmp/` for one-time checks
- **Organization**: Keep analysis with project files
- **Network drives**: Write directly to shared storage
- **CI/CD friendly**: Specify custom paths in automation

### Technical Details
- All three parameters are optional
- Empty string (`""`) can be used to skip exclusions
- Output directory created automatically if it doesn't exist
- Compatible with both Bash 4.0+ and Bash 3.2+

---

## Complete Feature Matrix

| Feature | v1 | v2 | v3 | v4 | v5 |
|---------|----|----|----|----|-----|
| **Core Features** |
| File cataloging | ✅ | ✅ | ✅ | ✅ | ✅ |
| Symlink detection | ✅ | ✅ | ✅ | ✅ | ✅ |
| File matching | ✅ | ✅ | ✅ | ✅ | ✅ |
| Video file detection | ✅ | ✅ | ✅ | ✅ | ✅ |
| CSV export | ✅ | ✅ | ✅ | ✅ | ✅ |
| Color output | ✅ | ✅ | ✅ | ✅ | ✅ |
| Detailed logging | ✅ | ✅ | ✅ | ✅ | ✅ |
| **Exclusions** |
| Auto-exclude dotfiles | ❌ | ✅ | ✅ | ✅ | ✅ |
| Auto-exclude dot directories | ❌ | ✅ | ✅ | ✅ | ✅ |
| Custom exclusion patterns | ❌ | ✅ | ✅ | ✅ | ✅ |
| **Performance** |
| Catalogs directories | ✅ | ✅ | ❌ | ❌ | ❌ |
| Optimized file detection | ❌ | ❌ | ✅ | ✅ | ✅ |
| **Usability** |
| Size in bytes only | ✅ | ✅ | ✅ | ❌ | ❌ |
| Human-readable sizes | ❌ | ❌ | ❌ | ✅ | ✅ |
| Dual size columns | ❌ | ❌ | ❌ | ✅ | ✅ |
| **Flexibility** |
| Fixed output location | ✅ | ✅ | ✅ | ✅ | ❌ |
| Custom output directory | ❌ | ❌ | ❌ | ❌ | ✅ |

---

## Migration Guide

### From v1 to v2
**Why upgrade:** Automatically exclude system files and dotfiles

**Changes needed:**
- Script name: `symlink-check.sh` → `symlink-check-v2.sh`
- Add optional exclusion patterns if needed

**Example:**
```bash
# Before (v1)
./symlink-check.sh /my/data

# After (v2) - automatic dotfile exclusion
./symlink-check-v2.sh /my/data

# After (v2) - with custom exclusions
./symlink-check-v2.sh /my/data "*.tmp,*.cache"
```

### From v2 to v3
**Why upgrade:** Faster execution, cleaner catalogs

**Changes needed:**
- Script name: `symlink-check-v2.sh` → `symlink-check-v3.sh`
- No command-line changes needed

**Impact:**
- Directories no longer appear in catalog
- 27% fewer entries to process
- Faster execution time

### From v3 to v4
**Why upgrade:** Easier to read file sizes

**Changes needed:**
- Script name: `symlink-check-v3.sh` → `symlink-check-v4.sh`
- CSV structure changes: `Size` → `Size_Bytes` + `Size_Human`

**Impact:**
- Any scripts parsing CSV need to handle new column names
- Two size columns instead of one

**CSV parsing update:**
```bash
# Before (v3)
awk -F',' '{print $3}' file_catalog.csv  # Size column

# After (v4)
awk -F',' '{print $3}' file_catalog.csv  # Size_Bytes column
awk -F',' '{print $4}' file_catalog.csv  # Size_Human column
```

### From v4 to v5
**Why upgrade:** Control where results are saved

**Changes needed:**
- Script name: `symlink-check-v4.sh` → `symlink-check-v5.sh`
- Optionally add third argument for custom output

**Example:**
```bash
# Before (v4) - fixed location
./symlink-check-v4.sh /my/data "*.tmp"
# Output: ./symlink_analysis/data/

# After (v5) - same behavior
./symlink-check-v5.sh /my/data "*.tmp"
# Output: ./symlink_analysis/data/

# After (v5) - custom location
./symlink-check-v5.sh /my/data "*.tmp" /tmp/analysis
# Output: /tmp/analysis/
```

---

## Recommendation

**For new users:** Start with **v5** (most features, most flexible)

**For existing users:**
- **v1 users**: Upgrade to v5 for all improvements
- **v2 users**: Upgrade to v5 for performance + sizes + flexibility
- **v3 users**: Upgrade to v5 for sizes + custom output
- **v4 users**: Upgrade to v5 for custom output directory

**Both modern and legacy versions available:**
- Bash 4.0+: Use `symlink-check-v5.sh`
- Bash 3.2+ (macOS): Use `symlink-check-legacy-v5.sh`

All versions remain available for specific use cases and compatibility needs.
