# Where to obtain the original dataset archive

The original `Shared bicycle data.zip` (about 101 MB) is **not included in this Moodle submission**:
Moodle accepts at most 200 MB, and the archive would duplicate the complete extracted data tree
already shipped under `raw/`. All data files needed to reproduce the project are present in `raw/`.

If you want the untouched original archive:

1. Zenodo record: https://doi.org/10.5281/zenodo.17415891 (CC BY-NC 4.0)
2. Public GitHub repository of this project: `<TO BE PROVIDED BEFORE SUBMISSION>`
   (the URL is intentionally left blank in this copy; fill it in before uploading to Moodle.
   The archive may be stored there; the extracted tree is definitely in this submission)

Expected SHA-256 of the original archive (recorded during the project):

```
662356AE3B1CCE76E51DC4128BCC18AC5FF3C77F46982036BAE34BDD2ACB6656
```

If you place the archive back into the project root (next to `run_pipeline.py`), `run_pipeline.py`
will detect it and can re-extract it into `raw/`. Without the archive it still runs: `stage_m0`
uses the submitted `raw/` tree directly.
