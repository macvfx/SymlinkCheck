#!/bin/bash

#==============================================================================
# Symbolic Link Analyzer & File Cataloger (Legacy Bash 3.2+ Compatible, Optimized v5)
#==============================================================================
# This script catalogs all files in a directory, identifies broken symbolic
# links, and searches for possible file matches by name.
#
# Compatible with Bash 3.2+ (macOS system bash)
#
# Performance optimizations:
# - Only catalogs files and symlinks (excludes directories)
# - Only matches files (not directories) when searching for broken symlink targets
# - Reduced unnecessary path resolution operations
# - Skips file type detection for symlinks (not needed for video detection)
#
# New in v4:
# - Added human-readable size column (converts bytes to KB, MB, GB, TB)
#
# New in v5:
# - Added optional output directory argument
# - Can specify custom location for analysis results
#
# Usage: ./symlink-check-legacy-v5.sh [path] [exclude_patterns] [output_dir]
# Arguments:
#   path             - Directory to analyze (default: current directory)
#   exclude_patterns - Comma-separated patterns to exclude (optional)
#   output_dir       - Custom output directory (default: ./symlink_analysis/<basename>)
#
# Examples:
#   ./symlink-check-legacy-v5.sh Test
#   ./symlink-check-legacy-v5.sh Test "*.tmp,*.bak"
#   ./symlink-check-legacy-v5.sh Test "*.tmp,*.bak" /tmp/analysis
#   ./symlink-check-legacy-v5.sh Test "" /tmp/analysis
#==============================================================================

# Configuration
SEARCH_PATH="${1:-.}"
EXCLUDE_PATTERNS="${2:-}"
OUTPUT_DIR_ARG="${3:-}"

# Create output directory based on argument or default location
SEARCH_BASENAME=$(basename "$(cd "$SEARCH_PATH" 2>/dev/null && pwd)" || basename "$SEARCH_PATH")
if [[ -n "$OUTPUT_DIR_ARG" ]]; then
    OUTPUT_DIR="$OUTPUT_DIR_ARG"
else
    OUTPUT_DIR="./symlink_analysis/${SEARCH_BASENAME}"
fi
CATALOG_FILE="${OUTPUT_DIR}/file_catalog.csv"
BROKEN_LINKS_FILE="${OUTPUT_DIR}/broken_symlinks.csv"
MATCHES_FILE="${OUTPUT_DIR}/possible_matches.csv"
LOG_FILE="${OUTPUT_DIR}/analysis.log"
TEMP_BROKEN="${OUTPUT_DIR}/.broken_symlinks.tmp"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Create output directory
mkdir -p "$OUTPUT_DIR"

# Resolve absolute paths
SEARCH_PATH_ABS=$(cd "$SEARCH_PATH" 2>/dev/null && pwd) || SEARCH_PATH_ABS="$SEARCH_PATH"
OUTPUT_DIR_ABS=$(cd "$OUTPUT_DIR" && pwd)

# Initialize log
echo "=== Symbolic Link Analysis Started: $(date) ===" > "$LOG_FILE"
echo "Search Path: $SEARCH_PATH_ABS" >> "$LOG_FILE"
if [[ -n "$EXCLUDE_PATTERNS" ]]; then
    echo "Additional Exclusions: $EXCLUDE_PATTERNS" >> "$LOG_FILE"
fi
echo ""

#==============================================================================
# Function: Log message
#==============================================================================
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

#==============================================================================
# Function: Convert bytes to human-readable format
#==============================================================================
human_readable_size() {
    local bytes=$1
    local units=("B" "KB" "MB" "GB" "TB")
    local unit_index=0
    local size=$bytes

    # Convert to float for division (using awk for Bash 3.2 compatibility)
    while [ $(echo "$size" | awk '{print ($1 >= 1024)}') -eq 1 ] && [ $unit_index -lt 4 ]; do
        size=$(echo "$size" | awk '{printf "%.2f", $1 / 1024}')
        unit_index=$((unit_index + 1))
    done

    # Format output
    if [ $unit_index -eq 0 ]; then
        echo "${bytes} B"
    else
        echo "$size ${units[$unit_index]}"
    fi
}

#==============================================================================
# Function: Check if file should be excluded
#==============================================================================
should_exclude() {
    local filepath="$1"
    local basename=$(basename "$filepath")
    local dirname=$(dirname "$filepath")

    # Always exclude dotfiles and dot directories
    if [[ "$basename" == .* ]]; then
        return 0  # Exclude
    fi

    # Check if path contains any dot directory
    if [[ "$filepath" =~ /\. ]]; then
        return 0  # Exclude
    fi

    # Check additional user-provided patterns
    if [[ -n "$EXCLUDE_PATTERNS" ]]; then
        IFS=',' read -ra PATTERNS <<< "$EXCLUDE_PATTERNS"
        for pattern in "${PATTERNS[@]}"; do
            pattern=$(echo "$pattern" | xargs)  # Trim whitespace
            if [[ "$basename" == $pattern ]]; then
                return 0  # Exclude
            fi
        done
    fi

    return 1  # Don't exclude
}

#==============================================================================
# Function: Print colored output
#==============================================================================
print_status() {
    local color=$1
    shift
    echo -e "${color}$*${NC}"
}

#==============================================================================
# STEP 1: Catalog all files with file type information
#==============================================================================
log "Step 1: Cataloging all files..."

print_status "$BLUE" "Creating comprehensive file catalog..."

# CSV header
echo "Path,Type,Size_Bytes,Size_Human,Permissions,Owner,Modified,File_Type,Is_Video" > "$CATALOG_FILE"

file_count=0
video_count=0

# Find only files and symlinks (exclude directories for performance)
find "$SEARCH_PATH" \( -type f -o -type l \) -print0 2>/dev/null | while IFS= read -r -d '' filepath; do
    # Get absolute path for comparison
    filepath_abs=$(cd "$(dirname "$filepath")" 2>/dev/null && pwd)/$(basename "$filepath") || filepath_abs="$filepath"

    # Skip if this is in our output directory
    if [[ "$filepath_abs" == "$OUTPUT_DIR_ABS"* ]]; then
        continue
    fi

    # Skip if file should be excluded (dotfiles, dot directories, custom patterns)
    if should_exclude "$filepath"; then
        continue
    fi

    file_count=$((file_count + 1))

    # Get file stats - handle both regular files and symlinks
    if [[ -e "$filepath" ]] || [[ -L "$filepath" ]]; then
        # Use stat with BSD flags (macOS)
        size=$(stat -f%z "$filepath" 2>/dev/null || echo "0")
        perms=$(stat -f%Sp "$filepath" 2>/dev/null || echo "unknown")
        owner=$(stat -f%Su "$filepath" 2>/dev/null || echo "unknown")
        modified=$(stat -f%Sm "$filepath" 2>/dev/null || echo "unknown")

        # Convert size to human-readable format
        size_human=$(human_readable_size "$size")

        # Determine entry type first
        if [[ -L "$filepath" ]]; then
            entry_type="symlink"
            # Skip file type detection for symlinks (performance optimization)
            file_type="symbolic link"
            is_video="no"
        elif [[ -f "$filepath" ]]; then
            entry_type="file"
            # Only run 'file' command on regular files
            file_type=$(file -b "$filepath" 2>/dev/null || echo "unknown")

            # Determine if video file
            is_video="no"
            if echo "$file_type" | grep -qiE "ISO Media.*(QuickTime|MP4)"; then
                is_video="yes"
                video_count=$((video_count + 1))
            elif echo "$file_type" | grep -qiE "^ISO Media$|^ISO Media[, ]"; then
                is_video="maybe"
            fi
        else
            entry_type="other"
            file_type="unknown"
            is_video="no"
        fi

        # Write to catalog (escape quotes in fields)
        echo "\"$filepath\",\"$entry_type\",\"$size\",\"$size_human\",\"$perms\",\"$owner\",\"$modified\",\"${file_type//\"/\"\"}\",\"$is_video\"" >> "$CATALOG_FILE"
    fi

    # Progress indicator
    if [ $((file_count % 100)) -eq 0 ]; then
        printf "." >&2
    fi
done

# Count results from catalog (since subshell doesn't preserve variables)
file_count=$(tail -n +2 "$CATALOG_FILE" | wc -l | tr -d ' ')
video_count=$(tail -n +2 "$CATALOG_FILE" | grep ',\"yes\"$' | wc -l | tr -d ' ')
if [[ -z "$video_count" ]]; then
    video_count="0"
fi

echo "" >&2
log "Cataloged $file_count files/entries"
log "Found $video_count video files"
print_status "$GREEN" "✓ File catalog saved to: $CATALOG_FILE"
echo ""

#==============================================================================
# STEP 2: Identify broken symbolic links
#==============================================================================
log "Step 2: Analyzing symbolic links..."

print_status "$BLUE" "Checking all symbolic links..."

# CSV header for broken links
echo "Symlink_Path,Target_Path,Target_Basename,Symlink_Dir,Status" > "$BROKEN_LINKS_FILE"

# Temporary file to store broken symlinks (replaces associative array)
> "$TEMP_BROKEN"

broken_count=0
valid_count=0

find "$SEARCH_PATH" -type l -print0 2>/dev/null | while IFS= read -r -d '' symlink; do
    # Get absolute path for comparison
    symlink_abs=$(cd "$(dirname "$symlink")" 2>/dev/null && pwd)/$(basename "$symlink") || symlink_abs="$symlink"

    # Skip if this is in our output directory
    if [[ "$symlink_abs" == "$OUTPUT_DIR_ABS"* ]]; then
        continue
    fi

    # Skip if symlink should be excluded
    if should_exclude "$symlink"; then
        continue
    fi

    # Get the target (could be relative or absolute)
    target=$(readlink "$symlink" 2>/dev/null)

    if [[ -z "$target" ]]; then
        continue
    fi

    # Check if target exists (handles both relative and absolute paths)
    symlink_dir=$(dirname "$symlink")

    # Try to resolve the target
    if [[ "$target" = /* ]]; then
        # Absolute path
        resolved_target="$target"
    else
        # Relative path - resolve from symlink directory
        resolved_target="$symlink_dir/$target"
    fi

    if [[ ! -e "$resolved_target" ]]; then
        broken_count=$((broken_count + 1))
        target_basename=$(basename "$target")
        echo "\"$symlink\",\"$target\",\"$target_basename\",\"$symlink_dir\",\"BROKEN\"" >> "$BROKEN_LINKS_FILE"
        # Store broken symlink info in temp file (tab-separated)
        echo "$symlink	$target_basename" >> "$TEMP_BROKEN"
        print_status "$RED" "✗ Broken: $symlink -> $target"
    else
        valid_count=$((valid_count + 1))
        echo "\"$symlink\",\"$target\",\"$(basename "$target")\",\"$symlink_dir\",\"VALID\"" >> "$BROKEN_LINKS_FILE"
        print_status "$GREEN" "✓ Valid: $symlink -> $target"
    fi
done

# Count results from files (since subshell doesn't preserve variables)
valid_count=$(grep ',\"VALID\"$' "$BROKEN_LINKS_FILE" | wc -l | tr -d ' ')
broken_count=$(grep ',\"BROKEN\"$' "$BROKEN_LINKS_FILE" | wc -l | tr -d ' ')
if [[ -z "$valid_count" ]]; then valid_count="0"; fi
if [[ -z "$broken_count" ]]; then broken_count="0"; fi

log "Found $valid_count valid symbolic links"
log "Found $broken_count broken symbolic links"
print_status "$YELLOW" "⚠ Broken symlinks report saved to: $BROKEN_LINKS_FILE"
echo ""

#==============================================================================
# STEP 3: Search for possible matches for broken symlinks
#==============================================================================
if [[ $broken_count -gt 0 ]]; then
    log "Step 3: Searching for possible file matches..."

    print_status "$BLUE" "Looking for files that might match broken symlink targets..."

    # CSV header for matches
    echo "Broken_Symlink,Original_Target,Target_Basename,Possible_Match,Match_Location,Match_Size,Similarity" > "$MATCHES_FILE"

    total_matches=0

    # Read broken symlinks from temp file (instead of associative array)
    while IFS=$'\t' read -r symlink target_basename; do
        print_status "$YELLOW" "\nSearching for: $target_basename (broken symlink: $symlink)"

        match_count=0

        # Search for files with matching basename (exact match)
        find "$SEARCH_PATH" -type f -name "$target_basename" -print0 2>/dev/null | while IFS= read -r -d '' match; do
            # Get absolute path for comparison
            match_abs=$(cd "$(dirname "$match")" 2>/dev/null && pwd)/$(basename "$match") || match_abs="$match"

            # Skip if this is in our output directory
            if [[ "$match_abs" == "$OUTPUT_DIR_ABS"* ]]; then
                continue
            fi

            # Skip if match should be excluded
            if should_exclude "$match"; then
                continue
            fi

            # Skip if this is the broken symlink itself
            if [[ "$match" -ef "$symlink" ]] 2>/dev/null; then
                continue
            fi

            # Get file info
            match_size=$(stat -f%z "$match" 2>/dev/null || echo "0")
            match_location=$(cd "$(dirname "$match")" 2>/dev/null && pwd)/$(basename "$match") || match_location="$match"

            # Determine similarity
            if [[ "$(basename "$match")" == "$target_basename" ]]; then
                similarity="EXACT_NAME"
            else
                similarity="PARTIAL_NAME"
            fi

            echo "\"$symlink\",\"$target_basename\",\"$target_basename\",\"$match\",\"$match_location\",\"$match_size\",\"$similarity\"" >> "$MATCHES_FILE"

            print_status "$GREEN" "  → Found: $match (size: $match_size bytes)"
            match_count=$((match_count + 1))
            total_matches=$((total_matches + 1))
        done

        # Also search for similar names (case-insensitive)
        find "$SEARCH_PATH" -type f -iname "$target_basename" -print0 2>/dev/null | while IFS= read -r -d '' match; do
            # Get absolute path for comparison
            match_abs=$(cd "$(dirname "$match")" 2>/dev/null && pwd)/$(basename "$match") || match_abs="$match"

            # Skip if this is in our output directory
            if [[ "$match_abs" == "$OUTPUT_DIR_ABS"* ]]; then
                continue
            fi

            # Skip if match should be excluded
            if should_exclude "$match"; then
                continue
            fi

            # Skip if already found in exact match
            if [[ "$(basename "$match")" == "$target_basename" ]]; then
                continue
            fi

            # Skip if this is the broken symlink itself
            if [[ "$match" -ef "$symlink" ]] 2>/dev/null; then
                continue
            fi

            match_size=$(stat -f%z "$match" 2>/dev/null || echo "0")
            match_location=$(cd "$(dirname "$match")" 2>/dev/null && pwd)/$(basename "$match") || match_location="$match"

            echo "\"$symlink\",\"$target_basename\",\"$target_basename\",\"$match\",\"$match_location\",\"$match_size\",\"CASE_INSENSITIVE\"" >> "$MATCHES_FILE"

            print_status "$BLUE" "  → Similar: $match (size: $match_size bytes)"
            match_count=$((match_count + 1))
            total_matches=$((total_matches + 1))
        done

        # Count matches for this symlink
        match_count=$(grep "^\"$symlink\"," "$MATCHES_FILE" 2>/dev/null | wc -l | tr -d ' ')
        if [[ -z "$match_count" ]]; then
            match_count="0"
        fi

        if [[ $match_count -eq 0 ]]; then
            print_status "$RED" "  ✗ No matches found for: $target_basename"
            echo "\"$symlink\",\"$target_basename\",\"$target_basename\",\"NO_MATCH\",\"N/A\",\"0\",\"NONE\"" >> "$MATCHES_FILE"
        fi
    done < "$TEMP_BROKEN"

    # Count total matches (excluding header and NO_MATCH entries)
    total_matches=$(grep -v ',\"NO_MATCH\",' "$MATCHES_FILE" | tail -n +2 | wc -l | tr -d ' ')

    log "Found $total_matches possible matches for broken symlinks"
    print_status "$GREEN" "✓ Possible matches saved to: $MATCHES_FILE"
else
    log "Step 3: Skipped (no broken symlinks found)"
fi

# Clean up temp file
rm -f "$TEMP_BROKEN"

#==============================================================================
# STEP 4: Generate summary report
#==============================================================================
echo ""
print_status "$BLUE" "================================"
print_status "$BLUE" "     ANALYSIS SUMMARY"
print_status "$BLUE" "================================"
echo ""
echo "Search Path: $SEARCH_PATH_ABS"
echo "Total Files Cataloged: $file_count"
echo "Video Files: $video_count"
echo "Valid Symbolic Links: $valid_count"
echo "Broken Symbolic Links: $broken_count"
if [[ $broken_count -gt 0 ]]; then
    echo "Possible Matches Found: $total_matches"
fi
echo ""
echo "Output Files:"
echo "  - File Catalog: $CATALOG_FILE"
echo "  - Broken Links: $BROKEN_LINKS_FILE"
if [[ $broken_count -gt 0 ]]; then
    echo "  - Matches: $MATCHES_FILE"
fi
echo "  - Log File: $LOG_FILE"
echo ""

log "Analysis completed successfully"
print_status "$GREEN" "✓ Analysis complete!"
