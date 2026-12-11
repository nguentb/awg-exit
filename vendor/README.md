# wg-easy v14 source bundle

`wg-easy-v14-source.tar.gz` is the complete, unmodified Git source archive of
https://github.com/wg-easy/wg-easy at commit
`380ff5c2f10e694bed903a3d82c48a6682ab53f8` (v14 branch).

Copyright and attribution notices are preserved in the source. The accompanying
LICENSE is the upstream Attribution-NonCommercial-ShareAlike 4.0 International
license. No ownership of upstream code is claimed.

The publish-bundle workflow builds this source, without modifying its Dockerfile
or application code. It publishes Docker save archives (amd64 and arm64), SHA-256
checksums and this source archive to the repository's own GitHub Release.
Installation loads those archives instead of pulling the upstream wg-easy image.
Base images and build dependencies are fetched only during release packaging.
