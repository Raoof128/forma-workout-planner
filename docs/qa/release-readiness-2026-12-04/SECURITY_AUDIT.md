# Build 3 defensive security review

Review scope includes auth and owner isolation, server-side validation, API and
gateway boundaries, token revocation, native file protection, privacy and
signed bundle inspection. The standard references are
[OWASP MASVS and MASTG](https://mas.owasp.org/),
[OWASP ASVS](https://asvs.owasp.org/) and
[OWASP API Security](https://owasp.org/projects/api-security-project).

| Baseline control              | Observed evidence                                                                                                                                   |
| ----------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------- |
| Local server and Worker tests | 121 server and 47 Worker cases passed, including account lifecycle, protected workspace, coach boundaries, and gateway assertions.                  |
| Semgrep                       | 226 rules, 142 files, 0 findings.                                                                                                                   |
| Gitleaks                      | Two fixed test fixture literals flagged. Their files contain synthetic Watch compatibility messages. Exact historical fingerprint exclusions added. |
| OSV                           | Two tooling-only advisories: `cross-spawn` under ESLint and `ws` under the Wrangler test/runtime harness. Corrected lockfile pins 7.1.2 and 8.23.0. |
| CycloneDX                     | Production dependency SBOM generated.                                                                                                               |
| Release protections           | Signed-binary, device protection, and other exact-build evidence pending.                                                                           |

The integrated follow-up scanned 406 commits with zero leaks, found zero
lockfile advisories and found zero Semgrep issues in 142 parsed JavaScript and
TypeScript targets. The scoped Semgrep run excluded two files above its 1 MB
limit and 29 files matched by its ignore patterns. Separate tests cover the
122 server cases and 47 Worker cases. SOL-23 independently reviewed the Watch
command and confirmed-summary boundaries. Source review, static scans,
synthetic test fixtures and local archive inspection supply the security
evidence. Production device protection and paired verification remain open.

A later history scan flagged the same synthetic deletion confirmation value
already used in account lifecycle fixtures. The new test now generates its
32-character code before calling the mocked request. The historical exception
matches only the original commit, file, rule and line. Rule and path coverage
remain enabled.

Final scans at `091fd8a` completed with zero exit statuses. Gitleaks
scanned 447 commits with zero leaks. Semgrep completed 226 rules on
142 JavaScript, TypeScript and adjacent files with zero findings. OSV
returned zero advisories for the lockfile and reported a deprecated,
unused ignore in the existing configuration. The production SBOM and
sanitised result files are in the private security evidence.

Signing, symbols, privacy manifests, extension isolation and the search
for selected Debug workspace identifiers have their own
[archive evidence](SIGNING_AND_RELEASE.md). Independent review found no
remaining known high or critical issue in the reviewed source. Broader file
coverage, physical storage and paired HealthKit behaviour still govern G15.

See the [findings register](FINDINGS_REGISTER.md) for remediation status and the
[test matrix](TEST_MATRIX.md) for execution results.
[Cross-spawn advisory](https://github.com/advisories/GHSA-ghv9-86vm-4v8m) ·
[ws advisory](https://github.com/advisories/GHSA-37g9-w4hg-h9qr)
