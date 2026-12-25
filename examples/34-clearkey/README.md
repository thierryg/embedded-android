# 34-clearkey: an encrypted video, from the key request to the picture

`clearkey.c` encrypts the samples of an MP4 file in memory, then plays them with `AMediaDrm`,
`AMediaCrypto`, and `AMediaCodec`. ClearKey is the scheme whose license is a plain JSON text:
it protects nothing, but it uses the same path as the commercial schemes.

    make check      # makes the file with ../34-mediacodec

| Option | Effect |
|---|---|
| none | encrypts, gets the license, decodes |
| `-n` | the server refuses the license: the first encrypted sample is refused |
| `-c` | does not encrypt: gives the reference checksum |

`aes.h` is a small AES-128, tested with the vector of FIPS 197 in the comment of `test.sh`.
