# `patch`

<!-- readmeter:views -->
![README](https://github.com/LIghtJUNction/gh-readmeter/releases/download/portfolio-readmeters/repo-1479895690.gif)![README views (estimated)](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fapi.github.com%2Frepos%2FLIghtJUNction%2Fgh-readmeter%2Freleases%2Fassets%2F872175409&query=%24.download_count&label=README%20%E6%9F%A5%E7%9C%8B%E6%AC%A1%E6%95%B0%EF%BC%88%E4%BC%B0%E7%AE%97%EF%BC%89&style=flat-square&labelColor=24292f&color=087f70)
<!-- /readmeter:views -->

Zero-overhead runtime hot-switch library for x86_64 Linux in **100% pure GAS assembly** (zero libc). Dynamically rewrites 5-byte canonical NOP slots (`0f 1f 44 00 00`) into `jmp rel32` (`e9 <rel32>`) and back with cross-page `mprotect`, CPU pipeline serialization (`mfence` + `cpuid`), and strict W^X restoration.

## API (`include/patch.inc`)

| Symbol | SysV ABI Signature | Description |
| --- | --- | --- |
| `PATCH_SLOT label` | GAS macro | Emits a 5-byte canonical NOP slot on the hot path |
| `patch_init` | `(rdi=slot, rsi=site, rdx=target) -> rax` | Snapshots original 5 bytes & encodes `jmp rel32` |
| `patch_enable` | `(rdi=slot) -> rax` | Patches slot to `jmp target`, serializes, restores RX |
| `patch_disable` | `(rdi=slot) -> rax` | Restores original 5 NOP bytes, serializes, restores RX |
| `patch_is_enabled` | `(rdi=slot) -> rax` | Returns `1` if active, `0` otherwise |

## Build & Test

```sh
asmr build
as -I include -I .asmr/include tests/test_patch.s -o build/test_patch.o
ld -nostdlib -static build/test_patch.o build/libpatch.a -o build/test_patch
./build/test_patch
```

## Documentation

[Project documentation](https://asmrsh.github.io/patch/) is generated from the package manifest and assembly source. Run `asmr docs` to open the same reference locally.
