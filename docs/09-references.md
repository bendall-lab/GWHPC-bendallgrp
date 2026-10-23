# 9. Reference data (genomes, annotations, aligner indexes)

## Design

| Copy | Location | Role |
|---|---|---|
| **Master** | `/GWSPH/groups/bendallgrp/shared_resources/references/refDB` (NFS) | Persistent, authoritative. Built by the [referenceDB](https://github.com/bendall-lab/referenceDB) workflow (its `db_dir`). |
| **Mirror** | `/scratch/bendallgrp/shared/references/refDB` (DSS) | Disposable cache that jobs actually read. Many jobs can read an index at once without loading NFS. |

The `referenceDB` workflow repository lives in `software/workflows/referenceDB`. Its results target is the master. Set its `build_dir` to scratch so build temp files stay off NFS.

Workflows never read the master for large files; they stage a reference into the mirror first and read it from there. Small files (FASTA headers, chrom sizes) are fine from either copy.

## Staging rule

`templates/project/rules/stage_reference.smk` is copied into every new project and included by the Snakefile. It provides:

- `ref_staged_for("indexes", "<index_id>", "STAR_2.7.11b")`: marker file; list it as a rule input to trigger staging of that item.
- `refdb("indexes", "<index_id>", "STAR_2.7.11b")`: absolute path inside the mirror. Also `refdb("sequences", "<id>", "fna")`, `refdb("annotations", "<id>", "gtf")`; categories are `sequences`, `annotations`, `indexes`, `genomes`, `datasets`.
- `ref_staged("GRCh38")` and `ref_path("GRCh38", "star_2.7.11b")`: the same by plain path under the refDB root, without the catalog.

```python
rule align:
    input:
        staged=ref_staged_for("indexes", "10x.gex-GRCh38-2024-A", "STAR_2.7.11b"),
        fastq="01_raw/{sample}.fq.gz",
    params:
        index=refdb("indexes", "10x.gex-GRCh38-2024-A", "STAR_2.7.11b"),
    ...
```

Mirror and master locations come from `references:` in `config.yaml`.

### Catalog and overlay

The referenceDB documentation (`README.md` pages and `catalog.tsv`) uses only paths relative to the refDB root, so the same files are valid in the master and the mirror. When the Snakefile is parsed, `stage_reference.smk` runs referenceDB's `workflow/scripts/refdb_config` (`references.config_script` in `config.yaml`) on the **master's** `catalog.tsv` with the **mirror** root, and puts the result in `config["referenceDB"]`. The overlay lists every item that exists on the master, whether or not it is in the mirror right now, so a purged mirror still resolves and the item is staged when a rule needs it. A name that is not in the catalog stops the workflow at parse time. If `config_script` is unset or fails, a warning is printed and only `ref_staged()`/`ref_path()` work.

To use the overlay outside Snakemake, or to supply your own with `--configfile`:

```bash
refdb_config -c $GROUP_ROOT/shared_resources/references/refDB/catalog.tsv /scratch/bendallgrp/shared/references/refDB > referenceDB.yaml
```

This needs the master's catalog regenerated with relative paths (`makedocs catalog` in referenceDB, or `snakemake docs`); `refdb_config` refuses an old catalog with absolute paths.

## Why the sync is written the way it is

- **Purge policy.** Scratch is purged ad hoc, per the Pegasus docs at the beginning of the month with a 30-day window, based on both mtime and atime. A purge removes individual files, so a reference directory can survive partially. A "directory exists" check would miss that, so staging always runs `rsync`, which is cheap when nothing changed and restores whatever is missing.
- **`--size-only`, no `-t`.** Unchanged files are compared by size alone and are not read, so the check itself doesn't touch access times. Copies get the time of copying as their mtime, so a fresh copy is safe for the whole window. Files that jobs read refresh their own access time. A reference nobody uses for the whole purge window will vanish and be restored on next use.
- **Index files that change size are fine; same-size content changes are not.** If an index is rebuilt in place with identical file sizes, `--size-only` will not notice. Build new indexes under a new directory name (tool version in the name, as in `star_2.7.11b`) rather than overwriting.
- **`flock`.** Several workflows may stage the same reference at once. Each rsync takes a lock in `/scratch/bendallgrp/shared/references/refDB.locks/`, and the rule and `sync-references.sh` use the same path.
- **`temp()` marker.** The marker disappears after consumers finish, so the next run that needs the reference stages again.
- **SLURM job, not a local rule.** Copying multi-GB indexes happens on a compute node, not the login node.

## Manual sync

```bash
scripts/sync-references.sh --dry-run             # preview
scripts/sync-references.sh GRCh38                # one reference
scripts/sync-references.sh                       # everything
```

Syncing one or more references also copies the top-level `README.md`, `catalog.tsv` and the category and species pages (no `--delete`, only those files), so the mirror can be browsed with `less`. The item pages travel with their items.

Running the last command at least every few weeks, and before the first of the month, keeps the mirror warm. Cron does not work on Pegasus: `/usr/bin/crontab` exists on the login nodes, but entries do not run. Run it by hand, or put it in a Snakemake project's first rule, which stages what it needs anyway. Slurm's `scrontab` (recurring jobs run by the scheduler) is a possible replacement; **VERIFY** that it is enabled on Pegasus (`scrontab -l`).

## Permissions

`shared_resources/references` and `refDB` are group-writable (2775) so any designated builder can run `referenceDB`. Once a reference is built, make it read-only: `chmod -R a-w <ref>`. The mirror is group-writable so any member's job can repair it.
