#!/usr/bin/env bash
# Sync reference data from the NFS master (refDB) to the DSS scratch mirror.
# Use it to pre-stage everything or to repair a purged mirror (cron does not work on Pegasus; see docs/09-references.md).
# Workflows normally stage on demand via templates/project/rules/stage_reference.smk.
#
# Usage: sync-references.sh [-n|--dry-run] [REF ...]
#   REF: path under the refDB root (e.g. GRCh38). Default: sync the whole tree.
# Env overrides: MASTER_REFS, MIRROR_REFS (plus GROUP_ROOT, SCRATCH_ROOT, UNIX_GROUP)
set -euo pipefail
# Resolve symlinks so the script works when run via local/bin/ (see docs/02-directory-layout.md)
SCRIPT_DIR="$(cd -P "$(dirname "$(readlink -f "${BASH_SOURCE[0]}" 2>/dev/null || echo "${BASH_SOURCE[0]}")")" && pwd)"
source "$SCRIPT_DIR/lib.sh"
parse_common_flags "$@"

MASTER_REFS="${MASTER_REFS:-$GROUP_ROOT/shared_resources/references/refDB}"
MIRROR_REFS="${MIRROR_REFS:-$SCRATCH_ROOT/shared/references/refDB}"

command -v flock >/dev/null || die "flock not found (run this on Pegasus, not macOS)"
[[ -d "$MASTER_REFS" ]] || die "master not found: $MASTER_REFS"

rsync_flags=(-rl --size-only --omit-dir-times --chmod=Dug+rwx,Do+rx,Dg+s,Fug+rw,Fo+r)
[[ "$DRY_RUN" == 1 ]] && rsync_flags+=(-n -v)

sync_one() {   # sync_one REF  ('' = whole tree)
    local ref="$1" src dst lock
    src="$MASTER_REFS${ref:+/$ref}"
    dst="$MIRROR_REFS${ref:+/$ref}"
    lock="$MIRROR_REFS.locks/${ref//\//__}.lock"
    [[ -d "$src" ]] || die "no such master reference: $src"
    mkdir -p "$(dirname "$lock")" "$dst"
    info "syncing ${ref:-<all>}: $src -> $dst"
    # Same lock path convention as stage_reference.smk, so the two never collide.
    flock "$lock" rsync "${rsync_flags[@]}" --delete "$src/" "$dst/"
}

# The documentation is relative-path only (catalog.tsv, README.md pages), so it is copied as is.
# A whole-tree sync already includes it; for single refs, copy the top-level and category pages too
# (item pages travel with their item), so the mirror can be browsed. No --delete: only these files.
sync_docs() {
    local lock="$MIRROR_REFS.locks/_docs.lock"
    mkdir -p "$(dirname "$lock")" "$MIRROR_REFS"
    info "syncing docs: catalog.tsv and category pages"
    flock "$lock" rsync "${rsync_flags[@]}" \
        --include='/catalog.tsv' --include='/README.md' \
        --include='/*/' --include='/*/README.md' --include='/genomes/*/' --include='/genomes/*/README.md' \
        --exclude='*' "$MASTER_REFS/" "$MIRROR_REFS/"
}

if [[ ${#REST_ARGS[@]} -eq 0 ]]; then
    sync_one ""
else
    for ref in "${REST_ARGS[@]}"; do sync_one "$ref"; done
    sync_docs
fi

# Workflows get absolute paths for the mirror from the master's catalog at launch time:
#   <referenceDB>/workflow/scripts/refdb_config -c "$MASTER_REFS/catalog.tsv" "$MIRROR_REFS" > referenceDB.yaml
