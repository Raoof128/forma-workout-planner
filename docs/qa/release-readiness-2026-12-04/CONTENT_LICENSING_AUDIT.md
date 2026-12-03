# Content licensing on build 3

The [provenance inventory](../release-readiness-2026-11-30/CONTENT_LICENSING_AUDIT.md)
enumerates historical guide sources, CC BY-SA, CC0, Unlicense entries, original
artwork, imported demos and bundled fonts. It records the existing decision to
retain the attributed CC BY-SA-derived guides in 1.0. Counsel sign-off on the
distribution terms and platform restrictions remains open.

This pass verifies source digests and generation stamps for native sheets,
and treats checked-in image, animation and media binary checks separately.
Preserve canonical exercise IDs, evidence-based general fitness guidance,
attributions and the Terms exception. A valid checksum is provenance
evidence. It does not resolve rights for distribution.

## Hold timer sound

The bundled `ios/FORMA/Sounds/hold-tone.caf` is a newly synthesised
1600 Hz sine cue generated without third-party recordings. It retains
the original duration of 180 ms. The Core Audio file has one channel,
44,100 Hz signed 16-bit PCM and 7,938 frames. The existing timer, mute
handling and playback path are unchanged. Verify playback on an iPhone.

To regenerate from the repository root with Python 3 and macOS Core Audio,
write a temporary wave file and convert it to the resource.

```sh
forma_tone_dir=$(mktemp -d)
python3 - "$forma_tone_dir/hold.wav" <<'PY'
import math
import struct
import sys
import wave

rate = 44100
frames = 7938
attack_frames = 441
release_frames = 2646
samples = bytearray()
for frame in range(frames):
    ramp = min(1, frame / attack_frames, (frames - 1 - frame) / release_frames)
    envelope = (1 - math.cos(math.pi * ramp)) / 2
    sample = round(5700 * envelope * math.sin(math.tau * 1600 * frame / rate))
    samples.extend(struct.pack("<h", sample))

with wave.open(sys.argv[1], "wb") as output:
    output.setparams((1, 2, rate, 0, "NONE", "not compressed"))
    output.writeframes(samples)
PY
afconvert -f caff -d LEI16 "$forma_tone_dir/hold.wav" "$forma_tone_dir/hold-tone.caf"
afinfo "$forma_tone_dir/hold-tone.caf"
shasum -a 256 "$forma_tone_dir/hold-tone.caf"
```

On the audit Mac, two conversions of the generated input matched
byte-for-byte at SHA-256
`187df88b0a7b747435c9a8e9a4be5ecc097082fc6d2d76ad95eaa8e4b29676da`.
Device playback remains a test item.

## FitnessScape clips

On 4 December 2026 the uploader's original YouTube pages identified FitnessScape
as the source and displayed video-specific Creative Commons reuse permission.
Both March 2024 captures preserve the licence field. The archived official
YouTube Help page described the platform's option as Creative Commons
Attribution 3.0 at that date.
[Half Rack archive](https://web.archive.org/web/20240317091125id_/https://www.youtube.com/watch?v=0I6q9NqK9tM) ·
[Hip Sled archive](https://web.archive.org/web/20240317183935id_/https://www.youtube.com/watch?v=L2_DUy_xy6U) ·
[YouTube Help archive](https://web.archive.org/web/20240320091808id_/https://support.google.com/youtube/answer/2797468?hl=en)

The nine published MP4s and their posters matched between web and iOS. All
nine MP4 hashes matched their manifests, and all eight Commons source hashes
matched the registry. Two clips use separate trims from Hip Sled.

| Published clip                    | Commons file revision                                                             |
| --------------------------------- | --------------------------------------------------------------------------------- |
| Bench press                       | [1145684665](https://commons.wikimedia.org/wiki/Special:PermanentLink/1145684665) |
| Bent-over row                     | [1145684662](https://commons.wikimedia.org/wiki/Special:PermanentLink/1145684662) |
| Deadlift                          | [1198177351](https://commons.wikimedia.org/wiki/Special:PermanentLink/1198177351) |
| Incline press                     | [1145684601](https://commons.wikimedia.org/wiki/Special:PermanentLink/1145684601) |
| Pull-ups                          | [1145684599](https://commons.wikimedia.org/wiki/Special:PermanentLink/1145684599) |
| Shoulder press                    | [1145684631](https://commons.wikimedia.org/wiki/Special:PermanentLink/1145684631) |
| Squat                             | [1145684703](https://commons.wikimedia.org/wiki/Special:PermanentLink/1145684703) |
| Hip Sled leg press and calf press | [1298941370](https://commons.wikimedia.org/wiki/Special:PermanentLink/1298941370) |

The uploader evidence addresses the earlier provenance gap. Commons still
lists the full videos for licence review, and 67 reviewed Commons revisions
contained no approval or permission ticket. The distributor must confirm
authority over underlying material and the applicable CC BY-SA terms for the
separate technique guides.
[Half Rack Commons full video](https://commons.wikimedia.org/wiki/Special:PermanentLink/1290991672) ·
[Commons licence review process](https://commons.wikimedia.org/wiki/Commons:License_review)
