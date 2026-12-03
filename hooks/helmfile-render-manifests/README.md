# helmfile-render-manifests

pre-commit hook that runs the **regular helmfile CLI** with an embedded helm (Helm v4 SDK, no helm
or helmfile install needed), writes its stdout to a file, and fails when the file was stale or the
output contains a `kind: Secret`.

Hook flags, then `--`, then any normal helmfile arguments (nothing is re-implemented):

```yaml
- repo: https://github.com/AvistoTelecom/helmfile
  rev: <sha or tag>
  hooks:
    - id: render-manifests
      alias: render-int
      args: [--output=int/manifests/manifests.yaml, --, -f, helmfile.yaml.gotmpl, -e, int, template]
```

| Hook flag | Default | |
|---|---|---|
| `--output` | required | file receiving helmfile's stdout |
| `--check` | false | don't write, only fail if stale |
| `--fail-on-secret` | true | fail on `kind: Secret` |

One hook entry per output file (e.g. per environment). Rendering ignores any kube context
(`KUBECONFIG=/dev/null`) so the output matches a CI render.

## Released binary

The hook does not build helmfile (a cold `go install` takes ~8Gi of disk and minutes): `run.sh`
downloads the `helmfile-render-manifests_<os>_<arch>` binary of the release pinned in its
`VERSION` (linux/darwin, amd64/arm64, ~180MB), checks it against the release `checksums.txt`, and
caches it under `$PREK_HOME` / `$PRE_COMMIT_HOME` (kept by the CI pre-commit components). Needs
`curl` or `wget`, and `sha256sum` or `shasum`.

| Variable | Default | |
|---|---|---|
| `HELMFILE_RENDER_MANIFESTS_BASE_URL` | `https://github.com/AvistoTelecom/helmfile/releases/download` | mirror of the releases |
| `HELMFILE_RENDER_MANIFESTS_CACHE` | `$PREK_HOME` or `$PRE_COMMIT_HOME` + `/helmfile-render-manifests` | download cache |

To release: set `VERSION` in `run.sh` to `render-manifests-<helmfile version>-<n>`, merge, then push
the same tag. `<helmfile version>` is the latest upstream `v*` tag merged in this fork
(`git describe --tags --abbrev=0 --match 'v[0-9]*'`) and `<n>` numbers the hook releases built on
it: start at `-1`, bump it for a hook change on the same helmfile version, restart at `-1` after
syncing a newer helmfile (e.g. `render-manifests-v1.8.2-1`, `render-manifests-v1.8.2-2`,
`render-manifests-v1.9.0-1`). The `render-manifests release` workflow builds the binaries and
publishes the GitHub release; it fails if the tag and `VERSION` differ, or if `VERSION` does not
match the helmfile version.
