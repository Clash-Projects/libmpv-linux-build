# Linux playback builds

Reusable Linux x64 libmpv runtime for LastWave, built on Ubuntu 24.04.

Run **Build Linux playback bundle** from the Actions tab with a new release tag,
or push a `v*` tag. The workflow builds and tests before publishing the release.
Pull requests build and test without publishing.

The recipe pins FFmpeg 7.1.3 and mpv 0.40.0 and verifies source archive SHA-256
checksums. FFmpeg retains its built-in decoders, demuxers, protocols and filters,
with OpenSSL HTTPS and zlib support. External codecs and filters, encoders,
muxers, devices and hardware accelerators are disabled. mpv enables ALSA,
PulseAudio and PipeWire, and disables optional features and scripting.
mpv still requires libass and libplacebo; this is not an audio-only mpv fork.

The tests load the packaged library without a build-directory loader override
and exercise PCM, AAC, Opus, MP3, FLAC, Vorbis and ALAC playback with EQ,
resampling, speed adjustment and playback EOF. Physical audio outputs and full
LastWave UI behavior still need testing on supported distributions.

Release assets include the runtime archive, SHA-256 checksums, build package
versions, and source archives for the upstream components and bundled Ubuntu
libraries. Copyright notices are included in the runtime archive.

The runtime requires a compatible Linux x64 host (Ubuntu 24.04 or newer glibc
baseline). It uses host glibc and audio services. Consume a pinned release and
verify its archive SHA-256; do not silently switch to the latest release.
