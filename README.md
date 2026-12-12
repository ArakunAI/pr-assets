# pr-assets

Screenshots and recordings for pull requests in [ArakunHQ/arakun](https://github.com/ArakunHQ/arakun)
and [ArakunHQ/arakun.dev](https://github.com/ArakunHQ/arakun.dev).
GitHub has no API to attach images to a pull request, so they live here and the
pull request links them.

## Uploading

From a checkout of either repository, name each image:

```sh
tools/pr-assets.sh "$TMPDIR/before.png" "$TMPDIR/after.png"
```

It puts them in a new folder, pushes, and prints the Markdown to paste into the
pull request. The script's header says how folders are named. Folders made before
the script existed (`cloudflare-overview-narrow`, `pr-macos-dynamic-icon`,
`pr-server-app`) keep their names, since pull requests link to them.

## Cleanup

Every Monday, the `Clean up old assets` workflow deletes upload folders older
than 90 days, unless an open pull request in either repository still links
them. After that, merged and closed pull requests show broken images. The
three older folders above are never deleted. To see what would go, run
`tools/cleanup.sh` (a dry run), or start the workflow by hand with `dry_run`
checked. Deleted files stay in git history, so the repository's clone size
does not shrink.

## Archive

Before it deletes anything, the cleanup runs the `Archive assets` workflow. It
packs the folders into a `.tar.gz` on a release named `archive-YYYY-MM-DD`,
and the release notes list each folder. If that upload fails, nothing is
deleted. To get a folder back, search the releases for its name, then:

```sh
gh release download archive-2026-12-14 -R ArakunHQ/pr-assets
tar -xzf pr-assets-*.tar.gz ./<folder>
```

To keep a copy of specific folders without deleting them, start `Archive
assets` by hand with their names (`dry_run` only builds the tarball), or run
`tools/archive.sh <folder>...` locally.

Screenshots are public: use made-up data, not real accounts, tokens, emails or
home-directory paths.
