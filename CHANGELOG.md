# Changelog

## Unreleased

- Add one development branch per application, a generator and a PR helper.
- Split Archyne into host and guest sources, shared Core bootstrap and metadata. Preserve the existing standalone install URL, update arguments and guest marker.
- Generate a catalog and standalone scripts, check for stale output, scan for common sensitive data and exercise isolated release and resolver tests.
