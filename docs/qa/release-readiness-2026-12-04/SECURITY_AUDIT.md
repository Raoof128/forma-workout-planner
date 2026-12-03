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

No dynamic exploit development or penetration run was performed. See the
[findings register](FINDINGS_REGISTER.md) for the remediation status of product
defects and the [test matrix](TEST_MATRIX.md) for commands and results.
[Cross-spawn advisory](https://github.com/advisories/GHSA-ghv9-86vm-4v8m) ·
[ws advisory](https://github.com/advisories/GHSA-37g9-w4hg-h9qr)
