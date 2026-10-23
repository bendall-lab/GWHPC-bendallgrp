# Stage reference data from the NFS master copy to the DSS scratch mirror.
# See docs/09-references.md for the rationale (purge policy, partial purges, locking).
#
# Usage in a workflow (after `configfile:`):
#     include: "rules/stage_reference.smk"
#     rule align:
#         input:
#             staged=ref_staged_for("indexes", "10x.gex-GRCh38-2024-A", "STAR_2.7.11b"),
#         params:
#             index=refdb("indexes", "10x.gex-GRCh38-2024-A", "STAR_2.7.11b"),   # mirror path, on DSS
#
# `refdb()` and `ref_staged_for()` look items up in the referenceDB catalog (every item on the
# master, present in the mirror or not). `ref_staged()` and `ref_path()` take a plain path under
# the refDB root, e.g. "GRCh38" or "indexes/<index_id>/STAR_2.7.11b", and do not need the catalog.
import os
import subprocess
import sys

import yaml

REF_MASTER = config["references"]["master"]
REF_MIRROR = config["references"]["mirror"]
# refDB's workflow/scripts/refdb_config; without it only ref_staged()/ref_path() work.
REF_CONFIG_SCRIPT = config["references"].get("config_script")


def _load_refdb():
    """Catalog of the master as a config overlay whose paths point into the mirror."""
    if not REF_CONFIG_SCRIPT:
        return {}
    cmd = [REF_CONFIG_SCRIPT, "-c", os.path.join(REF_MASTER, "catalog.tsv"), REF_MIRROR]
    try:
        out = subprocess.run(cmd, check=True, capture_output=True, text=True).stdout
    except (OSError, subprocess.CalledProcessError) as e:
        msg = (getattr(e, "stderr", "") or str(e)).strip()
        print(f"WARNING: no referenceDB overlay, refdb() unavailable: {msg}", file=sys.stderr)
        return {}
    return yaml.safe_load(out)["referenceDB"]


if "referenceDB" not in config:  # a project may supply its own overlay with --configfile
    config["referenceDB"] = _load_refdb()
REFDB = config["referenceDB"]


def refdb(category, *keys):
    """Mirror path (or sub-table) of a catalogued item, e.g.
    refdb("indexes", "<index_id>", "STAR_2.7.11b") or refdb("sequences", "<id>", "fna")."""
    node = REFDB
    try:
        for k in (category, *keys):
            node = node[k]
    except (KeyError, TypeError):
        raise WorkflowError(
            f"not in the referenceDB catalog: {'/'.join((category, *keys))} "
            f"(catalog: {REF_MASTER}/catalog.tsv)"
        )
    return node


def ref_path(ref, *parts):
    """Path inside the scratch mirror. Pair with ref_staged(ref) as a rule input."""
    return os.path.join(REF_MIRROR, ref, *parts)


def ref_staged(ref):
    """Marker that triggers staging of `ref`."""
    return f"ref_staged/{ref}.synced"


def ref_staged_for(category, *keys):
    """Marker that triggers staging of a catalogued item (give the item, not a file in it)."""
    item = refdb(category, *keys)
    if isinstance(item, dict):  # sequences/annotations: {dir, fna|gtf}
        item = item["dir"]
    if not isinstance(item, str):
        raise WorkflowError(f"{'/'.join((category, *keys))} is a group of items; name one item")
    return ref_staged(os.path.relpath(item, REF_MIRROR))


rule stage_reference:
    output:
        # temp(): marker is removed once consumers finish, so staging re-runs (and
        # repairs any purged files) on the next invocation that needs the reference.
        temp("ref_staged/{ref}.synced"),
    wildcard_constraints:
        ref=r"[^.].*",
    params:
        src=lambda wc: os.path.join(REF_MASTER, wc.ref),
        dst=lambda wc: os.path.join(REF_MIRROR, wc.ref),
        lock=lambda wc: f"{REF_MIRROR}.locks/{wc.ref.replace('/', '__')}.lock",
    threads: 1
    resources:
        mem_mb=1000,
        runtime=120,
    shell:
        r"""
        set -euo pipefail
        [ -d "{params.src}" ] || {{ echo "missing master reference: {params.src}" >&2; exit 1; }}
        mkdir -p "$(dirname "{params.lock}")" "{params.dst}"
        # --size-only and no -t: the mirror's mtimes are copy time, and unchanged files
        # are skipped without being read. rsync also restores files removed by a purge.
        flock "{params.lock}" rsync -rl --size-only --delete --omit-dir-times \
            --chmod=Dug+rwx,Do+rx,Dg+s,Fug+rw,Fo+r "{params.src}/" "{params.dst}/"
        mkdir -p "$(dirname {output})"
        touch {output}
        """
