# Trefor security review

## Scope and impact

This review records the initial audit of fixed-size buffers and table/stack
indexing in the Trefor sources. The confirmed issues were reachable through
crafted `.trf` inputs and produced out-of-bounds reads/writes or invalid memory
operations. The original findings below are historical; fixes have since been
applied and verified. No code-execution impact was demonstrated.

The full buffer inventory, boundary-test matrix, and representative sanitizer
traces are in [tests/BUFFER_AUDIT.md](tests/BUFFER_AUDIT.md). The findings below
are grouped by distinct failing code paths. Regression inputs remain in the
test corpus and pass with the current sanitizer build.

## Confirmed findings from the initial audit

| # | Severity | Location | Finding | Evidence |
|---|---|---|---|---|
| 1 | HIGH | `pass1.c:513` | An overlong card makes `LC-lcard-1` negative; it is passed to `memset` as a large unsigned size. | ASan `negative-size-param`; `21_card_header_256`, `_257`, `_511`. |
| 2 | HIGH | `pass1.c:1213, 1226, 1235`; `trefor.c:152` | An overlong include filename can overrun `FileName`; a related path-building/open operation reads past its global buffer. | ASan/UBSan; `23_include_name_254` through `_256`. |
| 3 | HIGH | `pass1.c:580` | Alias count can exceed the allocated alias table and write past its heap allocation. | ASan heap-buffer-overflow; `25_alias_count_2048`. |
| 4 | HIGH | `pass1.c:1248` | Include nesting can push the one-based cursor beyond the five-entry include-level arrays. | ASan/UBSan; `27_include_depth_5` and `_6`. |
| 5 | HIGH | `pass1.c:1141` | Node-table indexing reaches index 2048 in a 2048-entry table. | ASan/UBSan; `28_node_count_2047` and `_2048`. |
| 6 | HIGH | `pass2.c:440` | A 256-character alias overruns the fixed-size alias buffer. | ASan/UBSan; `24_alias_name_256`. |
| 7 | HIGH | `pass2.c:666` | A DO-variable name at the fixed limit writes beyond the `VARDO` array. | ASan/UBSan; `30_do_variable_64` and `_65`. |
| 8 | HIGH | `pass2.c:671` | DO nesting indexes beyond the 64-entry state stack. | ASan/UBSan; `31_do_depth_63` through `_65`. |
| 9 | HIGH | `pass2.c:643` | IF nesting indexes beyond the 256-entry state stack. | ASan/UBSan; `32_if_depth_255` through `_257`. |
| 10 | HIGH | `pass1.c:745`; `pass2.c:774` | Case nesting exceeds the case/state stack bounds. | ASan/UBSan; `33_case_depth_199` through `_201`. |
| 11 | HIGH | `pass2.c:514` | Alias expansion depth exceeds the 200-entry alias stack. | ASan/UBSan; `34_alias_depth_201`. |
| 12 | HIGH | `pass1.c:641` | Procedure count can index beyond the 32-entry procedure table. | ASan/UBSan; `37_procedure_count_32` and `_33`. |
| 13 | HIGH | `pass1.c:1054` | Call count can write beyond the allocated call table. | ASan heap-buffer-overflow; `38_call_count_256`. |

## Additional boundary risks resolved in the final pass

These static-review findings lacked isolated sanitizer reproducers in the
initial audit. The final pass adds bounds checks and targeted executable-level
validation:

| Severity | Location | Resolution and validation |
|---|---|---|
| MEDIUM | `pass1.c` `Lind`, `pass2.c`/`pass2_95.c` `Lindt` | Writes are bounded before indexing; one-based copies stop at `LC-1`. `corpus_22_local_index_256/257` pass under ASan/UBSan. |
| MEDIUM | `pass1.c` `Cind`/`Root` | One-based writes are guarded before index 256; the maximum valid index is 255. |
| MEDIUM | `pass1.c` profile tables; `tun.c` generated tables | Synonyms are capped against `Order`, `Pslsl`, and `Tslsl`; built-in word counts and storage are validated. A profile with 27 added synonyms succeeds; the 28th is rejected before writing. |
| MEDIUM | `trfu.c` `Letters[].Rule` | Rule length is checked before copying; 31 characters fit, and 32 are rejected. |
| MEDIUM | `trfu.c` command/argument fields | Configuration commands, accumulated compiler options, and filenames are checked against their 128-byte destinations before copying. |
| MEDIUM | `trefor.c`, `trefor_95.c` path handling | Include search joins and composed output paths are capacity-checked; empty output directories and overlong output paths return an error without underflow or truncation. |

The `LDEFMAX` definition-text and tested aggregate `LINDMAX` boundaries did not
produce sanitizer findings. The main text buffer's checked limit reports
`Internal buffer is full` and exits with status 32; it is not included as a
confirmed overflow.

## Validation

Final validation: regular and sanitizer CTest each pass **73/73**; the Perl
golden runner passes **60/60**. The OpenStella scan checks **42/42** files and
reports zero sanitizer findings, crashes, or timeouts (24 exit successfully;
18 return nonzero for ordinary processing errors). On macOS/AppleClang,
LeakSanitizer is disabled because the platform runtime does not support it;
AddressSanitizer and UndefinedBehaviorSanitizer are enabled.
