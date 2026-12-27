# Community gallery review

The gallery is an index of independently maintained apps. Inclusion records
a review of a particular release. Users decide whether to download, install
and enable it. CoveDock does not automatically install or run submissions.

## Submit a listing

Open a pull request adding one object to [listings.json](listings.json).
Start with the [synthetic example](../Tests/Gallery/sample.json). Run
`python3 Scripts/check-gallery.py --self-test` from the checkout.
Keep listing changes separate from changes to the validator or workflow.
Never attach signing keys, credentials or user data.

- Link a public source repository with a licence file, build instructions
  and a maintained support route. Give the licence identifier and state any
  separate asset licences. In the PR identify the release tag, exact commit
  and checksum of the distributed archive.
- Give the containing app and extension bundle IDs and signing Team ID.
  Provide Developer ID signing and notarisation evidence for the distributed
  app, including its embedded extension. Document how to verify the build.
- Explain every entitlement, permission prompt, outbound service, storage
  location, retention period and deletion procedure. Explicitly state when
  none apply. Describe behavior after denial, revocation and disabling.
- Link installation instructions with minimum OS, supported snapshot version,
  explicit enablement and uninstall steps. Explain how to remove the app,
  revoke permissions and clear remaining data. Identify who handles support.
- Include compatibility suite output and evidence of accessible labels,
  failure recovery and no ongoing work after disabling.

## Metadata v1

The [schema](schema.json) describes the array. The offline checker also
requires unique IDs, a child extension ID and printable, trimmed fields.
The initial format admits one widget per app, snapshot major 1 and macOS 26.
Use lower-case reverse-DNS bundle IDs. Source links use a GitHub repository
root over HTTPS. Link a Markdown guide under blob and the issues or discussions page in that repo.
This conservative first version excludes query strings, redirects encoded
in URLs, other hosts and direct installers. Review the final destinations
manually. Passing validation cannot prove ownership or software safety.

## Review and decisions

A maintainer independent of the submitter checks the diff, source and
release provenance, compares signed identifiers and entitlements to the
listing, verifies the archive checksum and checks the links. Review untrusted
code before running it and use an isolated test account. Record the reviewed
commit, checks, limitations and decision in the PR. Only merge a listing
after approval and green CI. Review ownership, release, permission and link
changes again. A listing is not a guarantee of future behavior.

Request changes for missing evidence. Reject impersonation, misleading
permissions, unsafe links, incompatible releases or failed lifecycle checks.
Give the reason and specific remediation in the PR. Authors can reply with
corrected evidence or open a linked appeal PR requesting another maintainer's
review. Record the outcome and rationale there. Report vulnerabilities via
[SECURITY.md](../SECURITY.md). Remove unsafe or abandoned listings through a
reviewed PR and require a new review before restoring them.

## Worked review

The Focus example passes the metadata checks. **Withhold publication.**
Its Team ID is fictional, its build is a development preview and there is
no notarised release or production host integration evidence. The author
could resubmit with a verified release and live provider checks. The example
stays under Tests and the initial gallery is empty.

## Browse offline (#59)

Open CoveDock Settings → Browse Extensions. The development app bundles
the reviewed listings at build time. Browsing reads that local copy and
does not fetch updates, install apps, launch providers or change enablement.
The gallery shows only compatible SDK 1 and macOS 26 entries. Missing or
invalid data shows an unavailable state. An empty index is expected until
the first listing is approved. Select a guide, source or support link to
open it in the browser.

For testing, use the synthetic fixture in a temporary app bundle only.
Verify that each link has a separate accessible name. Repeat with an SDK 2
entry and check it is hidden. Verify browsing leaves provider preferences
untouched. Production discovery and explicit enablement of a reviewed
third-party widget still require a published host extension point.
