# Security policy

## Report a vulnerability

Please use [GitHub's private vulnerability reporting](https://github.com/adamgrav/tallow/security/advisories/new) rather than a public issue. Say which version or commit you tested, what an attacker needs, what they gain, and how to reproduce it.

Tallow is maintained by one person in their spare time, with no bug bounty. Expect a first reply within two weeks, though that isn't guaranteed.

## Supported versions

Only the latest release gets security fixes, through a new release.

## In scope

- Tallow making network requests beyond Apple Maps looking up a place you searched for or your current location.
- Your location or settings leaving your Mac, or being readable by other users on it.
- Anything that leaves a display stuck in a wrong color, gray or inverted after Tallow quits or crashes, where quitting and relaunching doesn't put it right.
- The release workflow publishing something that wasn't built from the tagged commit.

Releases are signed ad hoc and not notarized; that's a known limitation rather than a vulnerability.
